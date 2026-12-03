const assert = require("node:assert/strict");
const { randomUUID } = require("node:crypto");
const { afterEach, test } = require("node:test");
const { NotFoundException } = require("@nestjs/common");
const { Test } = require("@nestjs/testing");
const { JwtService } = require("@nestjs/jwt");
process.env.JWT_ACCESS_SECRET ??=
  "test-only-jwt-secret-not-for-production-123456789";
const { DocumentsService } = require("../dist/documents/documents.service");
const { AppModule } = require("../dist/app.module");
const { DatabaseService } = require("../dist/database/database.service");
const {
  SupabaseStorageService,
} = require("../dist/documents/supabase-storage.service");

const workshopA = "workshop-a";
const workshopB = "workshop-b";
const orderA = "order-a";
const orderB = "order-b";

class MemoryDocuments {
  constructor() {
    this.orders = [
      { id: orderA, workshopId: workshopA, deletedAt: null },
      { id: orderB, workshopId: workshopB, deletedAt: null },
    ];
    this.documents = [];
    this.failCreate = false;
    this.serviceOrder = {
      findFirst: async ({ where }) =>
        this.orders.find(
          (order) =>
            order.id === where.id &&
            order.workshopId === where.workshopId &&
            order.deletedAt === null,
        ) ?? null,
    };
    this.orderDocument = {
      create: async ({ data }) => {
        if (this.failCreate) throw new Error("metadata persistence failed");
        const document = {
          ...data,
          createdAt: new Date(),
          updatedAt: new Date(),
          deletedAt: null,
        };
        this.documents.push(document);
        return document;
      },
      findMany: async ({ where }) =>
        this.documents.filter(
          (document) =>
            document.workshopId === where.workshopId &&
            document.serviceOrderId === where.serviceOrderId &&
            document.deletedAt === null,
        ),
      findFirst: async ({ where, include }) => {
        const document = this.documents.find(
          (item) =>
            item.id === where.id &&
            item.workshopId === where.workshopId &&
            item.deletedAt === null,
        );
        if (!document) return null;
        if (include?.serviceOrder) {
          return {
            ...document,
            serviceOrder: this.orders.find(
              (order) => order.id === document.serviceOrderId,
            ),
          };
        }
        return {
          id: document.id,
          storageKey: document.storageKey,
        };
      },
      updateMany: async ({ where, data }) => {
        const document = this.documents.find(
          (item) =>
            item.id === where.id &&
            item.workshopId === where.workshopId &&
            item.deletedAt === null,
        );
        if (!document) return { count: 0 };
        Object.assign(document, data);
        return { count: 1 };
      },
    };
  }
}

class MemoryStorage {
  constructor() {
    this.uploads = [];
    this.deletes = [];
    this.signedUrls = [];
    this.failUpload = false;
    this.failDelete = false;
  }
  async upload(...args) {
    if (this.failUpload) throw new Error("storage upload failed");
    this.uploads.push(args);
  }
  async delete(storageKey) {
    if (this.failDelete) throw new Error("storage delete failed");
    this.deletes.push(storageKey);
  }
  async createSignedUrl(...args) {
    this.signedUrls.push(args);
    return "https://storage.example/signed";
  }
}

function createService({
  maxFileSizeBytes = 10 * 1024 * 1024,
  signedUrlTtl = 120,
} = {}) {
  const database = new MemoryDocuments();
  const storage = new MemoryStorage();
  const config = {
    get: (key) =>
      ({
        DOCUMENT_MAX_FILE_SIZE_BYTES: maxFileSizeBytes,
        DOCUMENT_SIGNED_URL_TTL_SECONDS: signedUrlTtl,
      })[key],
  };
  return {
    database,
    storage,
    service: new DocumentsService(database, storage, config),
  };
}

const jpgFile = {
  originalname: "prueba.jpg",
  mimetype: "image/jpeg",
  buffer: Buffer.from([0xff, 0xd8, 0xff, 0x00]),
};

const pdfFile = {
  originalname: "ficha.pdf",
  mimetype: "application/pdf",
  buffer: Buffer.from("%PDF-1.7 contenido"),
};

test("sube JPG y PDF y persiste metadatos y checksum", async () => {
  const { database, storage, service } = createService();
  const jpg = await service.upload(workshopA, orderA, jpgFile);
  const pdf = await service.upload(workshopA, orderA, pdfFile);

  assert.equal(jpg.documentType, "IMAGE");
  assert.equal(jpg.mimeType, "image/jpeg");
  assert.equal(jpg.fileSize, String(jpgFile.buffer.length));
  assert.match(jpg.checksum, /^[a-f0-9]{64}$/);
  assert.equal(pdf.documentType, "PDF");
  assert.equal(pdf.mimeType, "application/pdf");
  assert.equal(database.documents.length, 2);
  assert.match(
    database.documents[0].storageKey,
    new RegExp(`^workshops/${workshopA}/orders/${orderA}/[\\w-]+\\.jpg$`),
  );
  assert.equal(storage.uploads.length, 2);
});

test("rechaza extensiones, MIME, firma y tamaño inválidos", async () => {
  const { storage, service } = createService({ maxFileSizeBytes: 12 });

  await assert.rejects(
    service.upload(workshopA, orderA, {
      ...jpgFile,
      originalname: "ejecutable.exe",
    }),
    (error) => error.getStatus() === 400,
  );
  await assert.rejects(
    service.upload(workshopA, orderA, {
      ...jpgFile,
      mimetype: "image/png",
    }),
    (error) => error.getStatus() === 400,
  );
  await assert.rejects(
    service.upload(workshopA, orderA, {
      ...jpgFile,
      buffer: Buffer.from("esto no es una imagen"),
    }),
    (error) => error.getStatus() === 400,
  );
  await assert.rejects(
    service.upload(workshopA, orderA, {
      ...pdfFile,
      buffer: Buffer.alloc(13, 1),
    }),
    (error) => error.getStatus() === 400,
  );
  assert.equal(storage.uploads.length, 0);
});

test("lista metadatos, genera URL temporal y elimina lógicamente", async () => {
  const { database, storage, service } = createService({
    signedUrlTtl: 120,
  });
  const uploaded = await service.upload(workshopA, orderA, jpgFile);
  const listed = await service.list(workshopA, orderA);
  assert.equal(listed.length, 1);
  assert.equal(listed[0].id, uploaded.id);
  assert.equal("storageKey" in listed[0], false);

  const download = await service.download(workshopA, uploaded.id);
  assert.equal(download.url, "https://storage.example/signed");
  assert.equal(download.expiresIn, 120);
  assert.equal(storage.signedUrls[0][1], 120);

  const removed = await service.remove(workshopA, uploaded.id);
  assert.equal(removed.id, uploaded.id);
  assert.equal(database.documents[0].deletedAt instanceof Date, true);
  assert.equal(storage.deletes.length, 1);
  assert.equal((await service.list(workshopA, orderA)).length, 0);
});

test("deniega documentos y órdenes de otro taller", async () => {
  const { storage, service } = createService();
  const uploaded = await service.upload(workshopA, orderA, jpgFile);

  await assert.rejects(
    service.upload(workshopA, orderB, jpgFile),
    NotFoundException,
  );
  await assert.rejects(service.list(workshopA, orderB), NotFoundException);
  await assert.rejects(
    service.download(workshopB, uploaded.id),
    NotFoundException,
  );
  await assert.rejects(
    service.remove(workshopB, uploaded.id),
    NotFoundException,
  );
  assert.equal(storage.signedUrls.length, 0);
  assert.equal(storage.deletes.length, 0);
});

test("no guarda metadata cuando Storage falla y compensa una falla de PostgreSQL", async () => {
  const { database, storage, service } = createService();
  storage.failUpload = true;
  await assert.rejects(service.upload(workshopA, orderA, jpgFile));
  assert.equal(database.documents.length, 0);

  storage.failUpload = false;
  database.failCreate = true;
  await assert.rejects(service.upload(workshopA, orderA, jpgFile));
  assert.equal(storage.deletes.length, 1);
  assert.equal(database.documents.length, 0);
});

test("conserva metadata activa si falla la eliminación en Storage", async () => {
  const { database, storage, service } = createService();
  const uploaded = await service.upload(workshopA, orderA, jpgFile);
  storage.failDelete = true;

  await assert.rejects(service.remove(workshopA, uploaded.id));
  assert.equal(database.documents[0].deletedAt, null);
});

const originalFetch = global.fetch;
afterEach(() => {
  global.fetch = originalFetch;
});

test("Supabase Storage usa bucket privado y maneja fallas sin exponer claves", async () => {
  const service = new SupabaseStorageService({
    get: (key) =>
      ({
        SUPABASE_URL: "https://project.supabase.co",
        SUPABASE_SERVICE_ROLE_KEY: "test-secret",
      })[key],
  });
  const requests = [];
  global.fetch = async (url, init) => {
    requests.push({ url: String(url), init });
    if (init.method === "POST" && String(url).includes("/sign/")) {
      return Response.json({ signedURL: "/object/sign/private?token=short" });
    }
    return new Response(null, { status: 200 });
  };

  await service.upload(
    "workshops/w/orders/o/doc.jpg",
    jpgFile.buffer,
    "image/jpeg",
  );
  const signedUrl = await service.createSignedUrl(
    "workshops/w/orders/o/doc.jpg",
    120,
  );
  await service.delete("workshops/w/orders/o/doc.jpg");

  assert.match(
    requests[0].url,
    /service-order-documents\/workshops\/w\/orders\/o\/doc\.jpg$/,
  );
  assert.match(
    requests[1].url,
    /\/storage\/v1\/object\/sign\/service-order-documents\/workshops\/w\/orders\/o\/doc\.jpg$/,
  );
  assert.equal(requests[0].init.headers.apikey, "test-secret");
  assert.equal(requests[1].init.body, JSON.stringify({ expiresIn: 120 }));
  assert.match(signedUrl, /^https:\/\/project\.supabase\.co\/storage\/v1\//);
  assert.equal(requests[2].init.method, "DELETE");

  global.fetch = async () => {
    throw new Error("network error");
  };
  await assert.rejects(service.upload("key", Buffer.from("x"), "image/jpeg"), {
    status: 503,
  });
});

test("endpoints HTTP autentican, limitan archivos y aíslan órdenes/documentos", async () => {
  const workshopId = randomUUID();
  const otherWorkshopId = randomUUID();
  const userId = randomUUID();
  const otherUserId = randomUUID();
  const serviceOrderId = randomUUID();
  const otherOrderId = randomUUID();
  const records = [];
  const database = {
    workshopMember: {
      findUnique: async ({ where }) => {
        const { workshopId: requestedWorkshop, userId: requestedUser } =
          where.workshopId_userId;
        if (requestedWorkshop === workshopId && requestedUser === userId) {
          return { role: "OWNER", isActive: true };
        }
        if (
          requestedWorkshop === otherWorkshopId &&
          requestedUser === otherUserId
        ) {
          return { role: "OWNER", isActive: true };
        }
        return null;
      },
    },
    serviceOrder: {
      findFirst: async ({ where }) =>
        [
          { id: serviceOrderId, workshopId },
          { id: otherOrderId, workshopId: otherWorkshopId },
        ].find(
          (order) =>
            order.id === where.id && order.workshopId === where.workshopId,
        ) ?? null,
    },
    orderDocument: {
      create: async ({ data }) => {
        const record = {
          ...data,
          createdAt: new Date(),
          updatedAt: new Date(),
          deletedAt: null,
        };
        records.push(record);
        return record;
      },
      findMany: async ({ where }) =>
        records.filter(
          (record) =>
            record.workshopId === where.workshopId &&
            record.serviceOrderId === where.serviceOrderId &&
            record.deletedAt === null,
        ),
      findFirst: async ({ where, include }) => {
        const record = records.find(
          (item) =>
            item.id === where.id &&
            item.workshopId === where.workshopId &&
            item.deletedAt === null,
        );
        if (!record) return null;
        if (include?.serviceOrder) {
          return {
            ...record,
            serviceOrder: { deletedAt: null },
          };
        }
        return { id: record.id, storageKey: record.storageKey };
      },
      updateMany: async ({ where, data }) => {
        const record = records.find(
          (item) =>
            item.id === where.id &&
            item.workshopId === where.workshopId &&
            item.deletedAt === null,
        );
        if (!record) return { count: 0 };
        Object.assign(record, data);
        return { count: 1 };
      },
    },
  };
  const storage = {
    upload: async () => {},
    delete: async () => {},
    createSignedUrl: async () => "https://storage.example/temporary",
  };
  const moduleRef = await Test.createTestingModule({
    imports: [AppModule],
  })
    .overrideProvider(DatabaseService)
    .useValue(database)
    .overrideProvider(SupabaseStorageService)
    .useValue(storage)
    .compile();
  const app = moduleRef.createNestApplication({ logger: false });
  app.setGlobalPrefix("api");
  await app.listen(0, "127.0.0.1");

  try {
    const jwt = app.get(JwtService);
    const token = await jwt.signAsync({
      sub: userId,
      workshopId,
      role: "OWNER",
    });
    const otherToken = await jwt.signAsync({
      sub: otherUserId,
      workshopId: otherWorkshopId,
      role: "OWNER",
    });
    const baseUrl = `http://127.0.0.1:${app.getHttpServer().address().port}/api`;
    const upload = async (name, type, contents, accessToken = token) => {
      const form = new FormData();
      form.append("file", new Blob([contents], { type }), name);
      return fetch(`${baseUrl}/v1/service-orders/${serviceOrderId}/documents`, {
        method: "POST",
        headers: { authorization: `Bearer ${accessToken}` },
        body: form,
      });
    };

    const noToken = await fetch(
      `${baseUrl}/v1/service-orders/${serviceOrderId}/documents`,
    );
    assert.equal(noToken.status, 401);

    const uploadedResponse = await upload(
      "foto.jpg",
      "image/jpeg",
      jpgFile.buffer,
    );
    assert.equal(uploadedResponse.status, 201);
    const uploaded = await uploadedResponse.json();
    assert.equal(uploaded.fileSize, String(jpgFile.buffer.length));

    const pdfResponse = await upload(
      "ficha.pdf",
      "application/pdf",
      pdfFile.buffer,
    );
    assert.equal(pdfResponse.status, 201);

    const invalid = await upload(
      "script.exe",
      "application/octet-stream",
      Buffer.from("bad"),
    );
    assert.equal(invalid.status, 400);

    const tooLarge = await upload(
      "large.pdf",
      "application/pdf",
      Buffer.alloc(10 * 1024 * 1024 + 1),
    );
    assert.equal(tooLarge.status, 413);

    const listedResponse = await fetch(
      `${baseUrl}/v1/service-orders/${serviceOrderId}/documents`,
      { headers: { authorization: `Bearer ${token}` } },
    );
    assert.equal(listedResponse.status, 200);
    assert.equal((await listedResponse.json()).length, 2);

    const ownDownload = await fetch(
      `${baseUrl}/v1/documents/${uploaded.id}/download`,
      { headers: { authorization: `Bearer ${token}` } },
    );
    assert.equal(ownDownload.status, 200);
    assert.equal(
      (await ownDownload.json()).url,
      "https://storage.example/temporary",
    );

    const foreignOrder = await fetch(
      `${baseUrl}/v1/service-orders/${serviceOrderId}/documents`,
      { headers: { authorization: `Bearer ${otherToken}` } },
    );
    assert.equal(foreignOrder.status, 404);
    const foreignDocument = await fetch(
      `${baseUrl}/v1/documents/${uploaded.id}/download`,
      { headers: { authorization: `Bearer ${otherToken}` } },
    );
    assert.equal(foreignDocument.status, 404);

    const removed = await fetch(`${baseUrl}/v1/documents/${uploaded.id}`, {
      method: "DELETE",
      headers: { authorization: `Bearer ${token}` },
    });
    assert.equal(removed.status, 200);
    assert.ok(records.find((item) => item.id === uploaded.id).deletedAt);
  } finally {
    await app.close();
  }
});
