const assert = require("node:assert/strict");
const { randomUUID } = require("node:crypto");
const { after, before, test } = require("node:test");
const { Test } = require("@nestjs/testing");
const { ValidationPipe } = require("@nestjs/common");
const { Prisma } = require("@prisma/client");

process.env.JWT_ACCESS_SECRET ??=
  "test-only-jwt-secret-not-for-production-123456789";

const { AppModule } = require("../dist/app.module");
const { DatabaseService } = require("../dist/database/database.service");

function contains(value, filter) {
  if (value == null) return false;
  const candidate = String(value);
  return filter.mode === "insensitive"
    ? candidate.toLowerCase().includes(filter.contains.toLowerCase())
    : candidate.includes(filter.contains);
}

function matchesClient(client, where) {
  if (!client) return false;
  for (const [key, condition] of Object.entries(where)) {
    if (key === "OR") {
      if (
        !condition.some((filter) =>
          Object.entries(filter).some(([field, value]) => {
            if (field === "name" || field === "phone" || field === "document") {
              return contains(client[field], value);
            }
            return false;
          }),
        )
      ) {
        return false;
      }
    } else if (
      condition &&
      typeof condition === "object" &&
      "not" in condition
    ) {
      if (
        condition.not === null
          ? client[key] === null
          : client[key] === condition.not
      ) {
        return false;
      }
    } else if (client[key] !== condition) {
      return false;
    }
  }
  return true;
}

function matchesOrder(order, where, clients) {
  for (const [key, condition] of Object.entries(where)) {
    if (key === "OR") {
      const matches = condition.some((filter) => {
        if (filter.orderNumber)
          return contains(order.orderNumber, filter.orderNumber);
        if (filter.client) {
          const client = clients.find((item) => item.id === order.clientId);
          return Object.entries(filter.client).some(([field, value]) =>
            contains(client?.[field], value),
          );
        }
        return false;
      });
      if (!matches) return false;
    } else if (key === "orderDate") {
      if (condition.gte && order.orderDate < condition.gte) return false;
      if (condition.lte && order.orderDate > condition.lte) return false;
    } else if (
      condition &&
      typeof condition === "object" &&
      "not" in condition
    ) {
      if (
        condition.not === null
          ? order[key] === null
          : order[key] === condition.not
      ) {
        return false;
      }
    } else if (order[key] !== condition) {
      return false;
    }
  }
  return true;
}

class MemoryPrisma {
  constructor() {
    this.users = [];
    this.workshops = [];
    this.memberships = [];
    this.refreshTokens = [];
    this.clients = [];
    this.serviceOrders = [];
    this.orderItems = [];
    this.transactionCount = 0;

    this.user = {
      findUnique: async ({ where, include, select }) => {
        const user = this.users.find((item) => item.email === where.email);
        if (!user) return null;
        if (include?.memberships) {
          const memberships = this.memberships
            .filter((item) => item.userId === user.id && item.isActive)
            .sort((a, b) => a.createdAt - b.createdAt)
            .map((item) => ({
              ...item,
              workshop: this.workshops.find(
                (workshop) => workshop.id === item.workshopId,
              ),
            }));
          return { ...user, memberships };
        }
        if (select) return { id: user.id };
        return user;
      },
      create: async ({ data, select }) => {
        const user = { ...data, createdAt: new Date() };
        this.users.push(user);
        return select
          ? { id: user.id, name: user.name, email: user.email }
          : user;
      },
    };

    this.workshop = {
      create: async ({ data }) => {
        const workshop = { ...data, createdAt: new Date() };
        this.workshops.push(workshop);
        return { id: workshop.id, name: workshop.name };
      },
    };

    this.workshopMember = {
      create: async ({ data }) => {
        const membership = { ...data, isActive: true, createdAt: new Date() };
        this.memberships.push(membership);
        return { role: membership.role };
      },
      findMany: async ({ where, orderBy }) =>
        this.memberships
          .filter(
            (item) =>
              item.userId === where.userId && item.isActive === where.isActive,
          )
          .sort((a, b) =>
            orderBy?.createdAt === "asc" ? a.createdAt - b.createdAt : 0,
          )
          .map((item) => ({
            ...item,
            workshop: this.workshops.find(
              (workshop) => workshop.id === item.workshopId,
            ),
          })),
      findUnique: async ({ where }) => {
        const key = where.workshopId_userId;
        const membership = this.memberships.find(
          (item) =>
            item.workshopId === key.workshopId && item.userId === key.userId,
        );
        return membership
          ? { role: membership.role, isActive: membership.isActive }
          : null;
      },
    };

    this.refreshToken = {
      create: async ({ data }) => {
        const token = {
          id: randomUUID(),
          revokedAt: null,
          createdAt: new Date(),
          ...data,
        };
        this.refreshTokens.push(token);
        return token;
      },
      findUnique: async ({ where }) => {
        const token = this.refreshTokens.find(
          (item) => item.tokenHash === where.tokenHash,
        );
        if (!token) return null;
        const membership = this.memberships.find(
          (item) =>
            item.userId === token.userId &&
            item.workshopId === token.workshopId,
        );
        if (!membership) return null;
        return {
          ...token,
          membership: {
            ...membership,
            user: this.users.find((item) => item.id === token.userId),
            workshop: this.workshops.find(
              (item) => item.id === token.workshopId,
            ),
          },
        };
      },
      updateMany: async ({ where, data }) => {
        const token = this.refreshTokens.find((item) => {
          if (where.id && item.id !== where.id) return false;
          if (where.tokenHash && item.tokenHash !== where.tokenHash)
            return false;
          if (where.revokedAt === null && item.revokedAt !== null) return false;
          if (where.expiresAt?.gt && item.expiresAt <= where.expiresAt.gt)
            return false;
          return true;
        });
        if (!token) return { count: 0 };
        Object.assign(token, data);
        return { count: 1 };
      },
    };

    this.client = {
      create: async ({ data }) => {
        if (
          data.document &&
          this.clients.some(
            (client) =>
              client.workshopId === data.workshopId &&
              client.document === data.document,
          )
        ) {
          throw new Prisma.PrismaClientKnownRequestError("Unique constraint", {
            code: "P2002",
            clientVersion: "test",
          });
        }
        const client = {
          id: randomUUID(),
          createdAt: new Date(),
          updatedAt: new Date(),
          deletedAt: null,
          ...data,
        };
        this.clients.push(client);
        return client;
      },
      findMany: async ({ where, skip, take }) =>
        this.clients
          .filter((client) => matchesClient(client, where))
          .sort((a, b) => a.name.localeCompare(b.name))
          .slice(skip, skip + take),
      findFirst: async ({ where }) =>
        this.clients.find((client) => matchesClient(client, where)) ?? null,
      count: async ({ where }) =>
        this.clients.filter((client) => matchesClient(client, where)).length,
      updateMany: async ({ where, data }) => {
        const matches = this.clients.filter((client) =>
          matchesClient(client, where),
        );
        if (
          data.document &&
          this.clients.some(
            (client) =>
              client.workshopId === where.workshopId &&
              client.id !== where.id &&
              client.document === data.document,
          )
        ) {
          throw new Prisma.PrismaClientKnownRequestError("Unique constraint", {
            code: "P2002",
            clientVersion: "test",
          });
        }
        for (const client of matches) {
          Object.assign(client, data, { updatedAt: new Date() });
        }
        return { count: matches.length };
      },
    };

    this.serviceOrder = {
      create: async ({ data }) => {
        if (
          this.serviceOrders.some(
            (order) =>
              order.workshopId === data.workshopId &&
              order.orderNumber === data.orderNumber,
          )
        ) {
          throw new Prisma.PrismaClientKnownRequestError("Unique constraint", {
            code: "P2002",
            clientVersion: "test",
          });
        }
        const order = {
          id: randomUUID(),
          paymentStatus: "PENDING",
          deletedAt: null,
          createdAt: new Date(),
          updatedAt: new Date(),
          paidAt: null,
          ...data,
          orderedAt: data.orderDate ?? new Date(),
          orderDate: data.orderDate ?? new Date(),
        };
        this.serviceOrders.push(order);
        return order;
      },
      findMany: async ({ where, include, skip, take }) =>
        this.serviceOrders
          .filter((order) => matchesOrder(order, where, this.clients))
          .sort((a, b) => b.orderDate - a.orderDate)
          .slice(skip, skip + take)
          .map((order) => this.includeOrder(order, include)),
      findFirst: async ({ where, include }) => {
        const order = this.serviceOrders.find((item) =>
          matchesOrder(item, where, this.clients),
        );
        return order ? this.includeOrder(order, include) : null;
      },
      count: async ({ where }) =>
        this.serviceOrders.filter((order) =>
          matchesOrder(order, where, this.clients),
        ).length,
      updateMany: async ({ where, data }) => {
        const matches = this.serviceOrders.filter((order) =>
          matchesOrder(order, where, this.clients),
        );
        for (const order of matches) {
          Object.assign(order, data, { updatedAt: new Date() });
        }
        return { count: matches.length };
      },
    };

    this.orderItem = {
      createMany: async ({ data }) => {
        this.orderItems.push(
          ...data.map((item) => ({
            id: randomUUID(),
            createdAt: new Date(),
            updatedAt: new Date(),
            ...item,
          })),
        );
        return { count: data.length };
      },
      deleteMany: async ({ where }) => {
        const originalLength = this.orderItems.length;
        this.orderItems = this.orderItems.filter(
          (item) =>
            item.serviceOrderId !== where.serviceOrderId ||
            item.workshopId !== where.workshopId,
        );
        return { count: originalLength - this.orderItems.length };
      },
    };

    this.$transaction = async (callback) => {
      this.transactionCount += 1;
      if (Array.isArray(callback)) return Promise.all(callback);
      return callback(this);
    };
  }

  includeOrder(order, include) {
    if (!include) return order;
    return {
      ...order,
      ...(include.client
        ? {
            client: this.clients.find((client) => client.id === order.clientId),
          }
        : {}),
      ...(include.items
        ? {
            items: this.orderItems.filter(
              (item) =>
                item.serviceOrderId === order.id &&
                item.workshopId === order.workshopId,
            ),
          }
        : {}),
    };
  }
}

let app;
let prisma;
let baseUrl;

async function call(path, { method = "GET", body, accessToken } = {}) {
  const response = await fetch(`${baseUrl}${path}`, {
    method,
    headers: {
      ...(body ? { "content-type": "application/json" } : {}),
      ...(accessToken ? { authorization: `Bearer ${accessToken}` } : {}),
    },
    ...(body ? { body: JSON.stringify(body) } : {}),
  });
  const payload = response.status === 204 ? undefined : await response.json();
  return { response, payload };
}

before(async () => {
  prisma = new MemoryPrisma();
  const moduleRef = await Test.createTestingModule({ imports: [AppModule] })
    .overrideProvider(DatabaseService)
    .useValue(prisma)
    .compile();

  app = moduleRef.createNestApplication({ logger: false });
  app.setGlobalPrefix("api");
  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
    }),
  );
  await app.listen(0, "127.0.0.1");
  baseUrl = `http://127.0.0.1:${app.getHttpServer().address().port}`;
});

after(async () => {
  if (app) await app.close();
});

test("registro, login, protección, aislamiento, refresh y logout", async () => {
  const password = "NeedlesAndThread2026!";
  const registerA = await call("/api/v1/auth/register", {
    method: "POST",
    body: {
      name: "Ana Costura",
      email: "ANA@example.com",
      password,
      workshopName: "Taller Ana",
    },
  });

  assert.equal(registerA.response.status, 201);
  assert.equal(prisma.transactionCount, 1);
  assert.equal(registerA.payload.user.email, "ana@example.com");
  assert.equal(registerA.payload.user.workshop.role, "OWNER");
  assert.ok(registerA.payload.accessToken);
  assert.ok(registerA.payload.refreshToken);
  assert.notEqual(
    prisma.refreshTokens[0].tokenHash,
    registerA.payload.refreshToken,
  );
  assert.notEqual(prisma.users[0].passwordHash, password);

  const secondAuthorizedWorkshop = {
    id: randomUUID(),
    name: "Taller Asociado",
  };
  prisma.workshops.push(secondAuthorizedWorkshop);
  prisma.memberships.push({
    userId: registerA.payload.user.id,
    workshopId: secondAuthorizedWorkshop.id,
    role: "MANAGER",
    isActive: true,
    createdAt: new Date(Date.now() + 1),
  });

  const duplicate = await call("/api/v1/auth/register", {
    method: "POST",
    body: {
      name: "Ana Costura",
      email: "ana@example.com",
      password,
      workshopName: "Otro taller",
    },
  });
  assert.equal(duplicate.response.status, 409);

  const untrustedWorkshopId = await call("/api/v1/auth/register", {
    method: "POST",
    body: {
      name: "Eva",
      email: "eva@example.com",
      password,
      workshopName: "Taller Eva",
      workshopId: registerA.payload.user.workshop.id,
    },
  });
  assert.equal(untrustedWorkshopId.response.status, 400);

  const login = await call("/api/v1/auth/login", {
    method: "POST",
    body: { email: "ANA@example.com", password },
  });
  assert.equal(login.response.status, 200);
  assert.equal(
    login.payload.user.workshop.id,
    registerA.payload.user.workshop.id,
  );
  assert.deepEqual(
    login.payload.user.workshops.map(({ id, role }) => ({ id, role })),
    [
      { id: registerA.payload.user.workshop.id, role: "OWNER" },
      { id: secondAuthorizedWorkshop.id, role: "MANAGER" },
    ],
  );

  const selectedWorkshopLogin = await call("/api/v1/auth/login", {
    method: "POST",
    body: {
      email: "ana@example.com",
      password,
      workshopId: secondAuthorizedWorkshop.id,
    },
  });
  assert.equal(selectedWorkshopLogin.response.status, 200);
  assert.equal(
    selectedWorkshopLogin.payload.user.workshop.id,
    secondAuthorizedWorkshop.id,
  );
  const selectedWorkshopMe = await call("/api/v1/auth/me", {
    accessToken: selectedWorkshopLogin.payload.accessToken,
  });
  assert.equal(
    selectedWorkshopMe.payload.workshopId,
    secondAuthorizedWorkshop.id,
  );

  const wrongPassword = await call("/api/v1/auth/login", {
    method: "POST",
    body: { email: "ana@example.com", password: "WrongPassword2026!" },
  });
  assert.equal(wrongPassword.response.status, 401);

  const anonymous = await call("/api/v1/auth/me");
  assert.equal(anonymous.response.status, 401);

  const registerB = await call("/api/v1/auth/register", {
    method: "POST",
    body: {
      name: "Bia Costura",
      email: "bia@example.com",
      password,
      workshopName: "Taller Bia",
    },
  });
  assert.equal(registerB.response.status, 201);
  assert.notEqual(
    registerA.payload.user.workshop.id,
    registerB.payload.user.workshop.id,
  );

  const foreignWorkshopLogin = await call("/api/v1/auth/login", {
    method: "POST",
    body: {
      email: "ana@example.com",
      password,
      workshopId: registerB.payload.user.workshop.id,
    },
  });
  assert.equal(foreignWorkshopLogin.response.status, 401);
  assert.deepEqual(foreignWorkshopLogin.payload, wrongPassword.payload);

  const meA = await call(
    `/api/v1/auth/me?workshopId=${registerB.payload.user.workshop.id}`,
    { accessToken: registerA.payload.accessToken },
  );
  assert.equal(meA.response.status, 200);
  assert.equal(meA.payload.workshopId, registerA.payload.user.workshop.id);
  assert.equal(meA.payload.userId, registerA.payload.user.id);

  const membershipA = prisma.memberships.find(
    (membership) => membership.userId === registerA.payload.user.id,
  );
  membershipA.isActive = false;
  const inactiveMember = await call("/api/v1/auth/me", {
    accessToken: registerA.payload.accessToken,
  });
  assert.equal(inactiveMember.response.status, 401);
  membershipA.isActive = true;

  const rotated = await call("/api/v1/auth/refresh", {
    method: "POST",
    body: { refreshToken: registerA.payload.refreshToken },
  });
  assert.equal(rotated.response.status, 200);
  assert.notEqual(rotated.payload.refreshToken, registerA.payload.refreshToken);
  assert.equal(rotated.payload.user.workshops.length, 2);

  const replay = await call("/api/v1/auth/refresh", {
    method: "POST",
    body: { refreshToken: registerA.payload.refreshToken },
  });
  assert.equal(replay.response.status, 401);

  const logout = await call("/api/v1/auth/logout", {
    method: "POST",
    body: { refreshToken: rotated.payload.refreshToken },
  });
  assert.equal(logout.response.status, 204);

  const loggedOutRefresh = await call("/api/v1/auth/refresh", {
    method: "POST",
    body: { refreshToken: rotated.payload.refreshToken },
  });
  assert.equal(loggedOutRefresh.response.status, 401);
});

test("clientes y órdenes respetan pertenencia, cálculos y validaciones", async () => {
  const password = "NeedlesAndThread2026!";
  const ownerC = await call("/api/v1/auth/register", {
    method: "POST",
    body: {
      name: "Carla",
      email: "carla@example.com",
      password,
      workshopName: "Taller Carla",
    },
  });
  const ownerD = await call("/api/v1/auth/register", {
    method: "POST",
    body: {
      name: "Diana",
      email: "diana@example.com",
      password,
      workshopName: "Taller Diana",
    },
  });
  const tokenC = ownerC.payload.accessToken;
  const tokenD = ownerD.payload.accessToken;

  const clientC = await call("/api/v1/clients", {
    method: "POST",
    accessToken: tokenC,
    body: {
      name: "Lucía Cliente",
      phone: "555-0101",
      email: "lucia@example.com",
      document: "ab-123",
    },
  });
  assert.equal(clientC.response.status, 201);
  assert.equal(clientC.payload.document, "AB-123");

  const duplicateDocument = await call("/api/v1/clients", {
    method: "POST",
    accessToken: tokenC,
    body: { name: "Duplicada", document: "ab-123" },
  });
  assert.equal(duplicateDocument.response.status, 409);

  const forgedWorkshop = await call("/api/v1/clients", {
    method: "POST",
    accessToken: tokenC,
    body: {
      name: "No autorizada",
      workshopId: ownerD.payload.user.workshop.id,
    },
  });
  assert.equal(forgedWorkshop.response.status, 400);

  const clientD = await call("/api/v1/clients", {
    method: "POST",
    accessToken: tokenD,
    body: { name: "Cliente Diana", phone: "555-0202" },
  });
  assert.equal(clientD.response.status, 201);

  const clientListC = await call("/api/v1/clients?page=1&pageSize=10", {
    accessToken: tokenC,
  });
  assert.equal(clientListC.response.status, 200);
  assert.equal(clientListC.payload.total, 1);
  assert.equal(clientListC.payload.items[0].id, clientC.payload.id);

  const clientSearch = await call("/api/v1/clients?q=AB-123", {
    accessToken: tokenC,
  });
  assert.equal(clientSearch.payload.total, 1);

  const clientUpdate = await call(`/api/v1/clients/${clientC.payload.id}`, {
    method: "PATCH",
    accessToken: tokenC,
    body: { name: "Lucía Actualizada", address: "Calle 1" },
  });
  assert.equal(clientUpdate.response.status, 200);
  assert.equal(clientUpdate.payload.name, "Lucía Actualizada");

  const clientForeign = await call(`/api/v1/clients/${clientD.payload.id}`, {
    accessToken: tokenC,
  });
  assert.equal(clientForeign.response.status, 404);
  const clientForeignUpdate = await call(
    `/api/v1/clients/${clientD.payload.id}`,
    { method: "PATCH", accessToken: tokenC, body: { name: "Intrusión" } },
  );
  assert.equal(clientForeignUpdate.response.status, 404);

  const invalidClient = await call("/api/v1/clients", {
    method: "POST",
    accessToken: tokenC,
    body: { name: "" },
  });
  assert.equal(invalidClient.response.status, 400);

  const createOrder = await call("/api/v1/service-orders", {
    method: "POST",
    accessToken: tokenC,
    body: {
      clientId: clientC.payload.id,
      orderNumber: "OS-C-001",
      orderDate: "2026-11-08T10:00:00.000Z",
      notes: "Ajustes",
      items: [
        { model: "Vestido", quantity: "2.500", unitPrice: "10.20" },
        { model: "Falda", quantity: "1.000", unitPrice: "3.15" },
      ],
    },
  });
  assert.equal(createOrder.response.status, 201);
  assert.equal(createOrder.payload.subtotal, "28.65");
  assert.deepEqual(
    createOrder.payload.items.map((item) => item.subtotal),
    ["25.5", "3.15"],
  );

  const invalidQuantity = await call("/api/v1/service-orders", {
    method: "POST",
    accessToken: tokenC,
    body: {
      clientId: clientC.payload.id,
      orderNumber: "OS-C-BAD",
      items: [{ model: "Prueba", quantity: "0", unitPrice: "10.00" }],
    },
  });
  assert.equal(invalidQuantity.response.status, 400);

  const foreignClientOrder = await call("/api/v1/service-orders", {
    method: "POST",
    accessToken: tokenC,
    body: {
      clientId: clientD.payload.id,
      orderNumber: "OS-C-FOREIGN",
      items: [{ model: "Prueba", quantity: "1", unitPrice: "1.00" }],
    },
  });
  assert.equal(foreignClientOrder.response.status, 404);

  const orderCId = createOrder.payload.id;
  const orderGet = await call(`/api/v1/service-orders/${orderCId}`, {
    accessToken: tokenC,
  });
  assert.equal(orderGet.response.status, 200);
  assert.equal(orderGet.payload.clientId, clientC.payload.id);

  const orderListC = await call(
    "/api/v1/service-orders?q=Lucía&paymentStatus=PENDING",
    { accessToken: tokenC },
  );
  assert.equal(orderListC.response.status, 200);
  assert.equal(orderListC.payload.total, 1);
  const orderListD = await call("/api/v1/service-orders", {
    accessToken: tokenD,
  });
  assert.equal(orderListD.payload.total, 0);

  const orderUpdate = await call(`/api/v1/service-orders/${orderCId}`, {
    method: "PATCH",
    accessToken: tokenC,
    body: {
      notes: "Terminar antes del viernes",
      items: [{ model: "Vestido", quantity: "3", unitPrice: "12.00" }],
    },
  });
  assert.equal(orderUpdate.response.status, 200);
  assert.equal(orderUpdate.payload.subtotal, "36");
  assert.equal(orderUpdate.payload.items.length, 1);

  const paid = await call(`/api/v1/service-orders/${orderCId}/payment`, {
    method: "PATCH",
    accessToken: tokenC,
    body: { paymentStatus: "PAID" },
  });
  assert.equal(paid.response.status, 200);
  assert.equal(paid.payload.paymentStatus, "PAID");
  assert.ok(paid.payload.paidAt);

  const foreignOrder = await call(`/api/v1/service-orders/${orderCId}`, {
    accessToken: tokenD,
  });
  assert.equal(foreignOrder.response.status, 404);

  const orderForD = await call("/api/v1/service-orders", {
    method: "POST",
    accessToken: tokenD,
    body: {
      clientId: clientD.payload.id,
      orderNumber: "OS-D-001",
      items: [{ model: "Blusa", quantity: "1", unitPrice: "5.00" }],
    },
  });
  assert.equal(orderForD.response.status, 201);
  const clientForeignDelete = await call(
    `/api/v1/clients/${clientC.payload.id}`,
    { method: "DELETE", accessToken: tokenD },
  );
  assert.equal(clientForeignDelete.response.status, 404);

  const clientDelete = await call(`/api/v1/clients/${clientC.payload.id}`, {
    method: "DELETE",
    accessToken: tokenC,
  });
  assert.equal(clientDelete.response.status, 200);
  const inactiveClients = await call("/api/v1/clients?status=inactive", {
    accessToken: tokenC,
  });
  assert.equal(inactiveClients.payload.total, 1);
  const activeClients = await call("/api/v1/clients", {
    accessToken: tokenC,
  });
  assert.equal(activeClients.payload.total, 0);
});
