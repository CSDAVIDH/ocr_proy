const { PrismaClient } = require("@prisma/client");

const TEST_DB_NAME = "confeccion_db_test";
const ALLOWED_HOSTS = new Set(["localhost", "127.0.0.1", "::1"]);
const FORBIDDEN_HOST_PATTERN = /(pooler|pgbouncer)/i;

function parsePostgresUrl(rawUrl, label) {
  if (!rawUrl || typeof rawUrl !== "string") {
    throw new Error(
      `${label} is required for isolated database constraint tests.`,
    );
  }

  let parsed;
  try {
    parsed = new URL(rawUrl.replace(/^postgres(ql)?:/i, "http:"));
  } catch {
    throw new Error(`${label} is not a valid PostgreSQL connection URL.`);
  }

  const protocol = rawUrl.split(":")[0]?.toLowerCase();
  const databaseName = decodeURIComponent(parsed.pathname.replace(/^\//, "")).split("/")[0];
  const host = parsed.hostname;

  if (protocol !== "postgres" && protocol !== "postgresql") {
    throw new Error(`${label} must use the postgresql:// scheme.`);
  }
  if (!host) {
    throw new Error(`${label} must include a database host.`);
  }
  if (FORBIDDEN_HOST_PATTERN.test(host) || FORBIDDEN_HOST_PATTERN.test(rawUrl)) {
    throw new Error(`${label} must not target a pgbouncer/pooler connection.`);
  }
  if (!ALLOWED_HOSTS.has(host)) {
    throw new Error(
      `${label} must target a local PostgreSQL host (localhost/127.0.0.1/::1).`,
    );
  }
  if (!databaseName) {
    throw new Error(`${label} must include a database name.`);
  }
  if (databaseName !== TEST_DB_NAME) {
    throw new Error(
      `${label} must target the isolated test database "${TEST_DB_NAME}".`,
    );
  }

  return { host, databaseName, url: rawUrl };
}

function assertNoDevUrlPointsToTestDb(label) {
  const rawUrl = process.env[label];
  if (!rawUrl || typeof rawUrl !== "string") return;
  let parsed;
  try {
    parsed = new URL(rawUrl.replace(/^postgres(ql)?:/i, "http:"));
  } catch {
    return;
  }
  const databaseName = decodeURIComponent(parsed.pathname.replace(/^\//, "")).split("/")[0];
  if (databaseName === TEST_DB_NAME) {
    throw new Error(
      `${label} must not point to the isolated test database; use ${label}_TEST for tests.`,
    );
  }
}

function assertSafeTestEnvironment() {
  assertNoDevUrlPointsToTestDb("DATABASE_URL");
  assertNoDevUrlPointsToTestDb("DIRECT_URL");

  const databaseUrlTest = process.env.DATABASE_URL_TEST;
  const directUrlTest = process.env.DIRECT_URL_TEST;
  const db = parsePostgresUrl(databaseUrlTest, "DATABASE_URL_TEST");
  const direct = parsePostgresUrl(directUrlTest, "DIRECT_URL_TEST");

  if (db.databaseName !== direct.databaseName || db.host !== direct.host) {
    throw new Error(
      "DATABASE_URL_TEST and DIRECT_URL_TEST must point to the same isolated local test database.",
    );
  }

  const devDatabaseUrl = process.env.DATABASE_URL;
  const devDirectUrl = process.env.DIRECT_URL;
  if (devDatabaseUrl && devDatabaseUrl !== databaseUrlTest) {
    const devDb = (() => {
      try {
        const p = new URL(devDatabaseUrl.replace(/^postgres(ql)?:/i, "http:"));
        return decodeURIComponent(p.pathname.replace(/^\//, "")).split("/")[0];
      } catch {
        return null;
      }
    })();
    if (devDb === TEST_DB_NAME) {
      throw new Error("DATABASE_URL must not point to the isolated test database.");
    }
  }
  if (devDirectUrl && devDirectUrl !== directUrlTest) {
    const devDb = (() => {
      try {
        const p = new URL(devDirectUrl.replace(/^postgres(ql)?:/i, "http:"));
        return decodeURIComponent(p.pathname.replace(/^\//, "")).split("/")[0];
      } catch {
        return null;
      }
    })();
    if (devDb === TEST_DB_NAME) {
      throw new Error("DIRECT_URL must not point to the isolated test database.");
    }
  }

  return db;
}

const target = assertSafeTestEnvironment();
const prisma = new PrismaClient({
  datasources: {
    db: {
      url: process.env.DATABASE_URL_TEST,
    },
  },
});

const checkConstraintsSql = `
DO $constraint_test$
DECLARE
  workshop_a UUID := gen_random_uuid();
  workshop_b UUID := gen_random_uuid();
  user_a UUID := gen_random_uuid();
  user_b UUID := gen_random_uuid();
  client_a UUID := gen_random_uuid();
  client_b UUID := gen_random_uuid();
  order_a UUID := gen_random_uuid();
  email_a TEXT := 'schema-check-' || gen_random_uuid()::text || '@example.invalid';
BEGIN
  INSERT INTO users (id, email, name, "passwordHash", "updatedAt")
    VALUES (user_a, email_a, 'Constraint Test A', 'not-a-real-login-hash', now());
  INSERT INTO users (id, email, name, "passwordHash", "updatedAt")
    VALUES (user_b, 'schema-check-' || user_b::text || '@example.invalid',
            'Constraint Test B', 'not-a-real-login-hash', now());
  INSERT INTO workshops (id, name, "updatedAt")
    VALUES (workshop_a, 'Constraint Test A', now()),
           (workshop_b, 'Constraint Test B', now());
  INSERT INTO workshop_members ("workshopId", "userId", role)
    VALUES (workshop_a, user_a, 'OWNER'), (workshop_b, user_b, 'OWNER');
  INSERT INTO clients (id, "workshopId", name, document, "updatedAt")
    VALUES (client_a, workshop_a, 'Client A', 'constraint-doc-a', now()),
           (client_b, workshop_b, 'Client B', NULL, now());

  BEGIN
    INSERT INTO users (id, email, name, "passwordHash", "updatedAt")
      VALUES (gen_random_uuid(), upper(email_a), 'Invalid Email', 'hash', now());
    RAISE EXCEPTION USING ERRCODE = 'P0001', MESSAGE = 'Email check was not enforced';
  EXCEPTION WHEN check_violation THEN
    NULL;
  END;

  BEGIN
    INSERT INTO users (id, email, name, "passwordHash", "updatedAt")
      VALUES (gen_random_uuid(), email_a, 'Duplicate Email', 'hash', now());
    RAISE EXCEPTION USING ERRCODE = 'P0001', MESSAGE = 'Duplicate email was accepted';
  EXCEPTION WHEN unique_violation THEN
    NULL;
  END;

  BEGIN
    INSERT INTO service_orders (id, "workshopId", "clientId", "createdById",
      "orderNumber", "updatedAt")
      VALUES (gen_random_uuid(), workshop_a, client_b, user_a, 'cross-client', now());
    RAISE EXCEPTION USING ERRCODE = 'P0001', MESSAGE = 'Cross-workshop client was accepted';
  EXCEPTION WHEN foreign_key_violation THEN
    NULL;
  END;

  BEGIN
    INSERT INTO clients (id, "workshopId", name, document, "updatedAt")
      VALUES (gen_random_uuid(), workshop_a, 'Duplicate Document',
        'constraint-doc-a', now());
    RAISE EXCEPTION USING ERRCODE = 'P0001', MESSAGE = 'Duplicate workshop document was accepted';
  EXCEPTION WHEN unique_violation THEN
    NULL;
  END;

  BEGIN
    INSERT INTO service_orders (id, "workshopId", "clientId", "createdById",
      "orderNumber", "updatedAt")
      VALUES (gen_random_uuid(), workshop_a, client_a, user_b, 'cross-creator', now());
    RAISE EXCEPTION USING ERRCODE = 'P0001', MESSAGE = 'Non-member order creator was accepted';
  EXCEPTION WHEN foreign_key_violation THEN
    NULL;
  END;

  INSERT INTO service_orders (id, "workshopId", "clientId", "createdById",
    "orderNumber", "updatedAt")
    VALUES (order_a, workshop_a, client_a, user_a, 'valid-order', now());

  BEGIN
    INSERT INTO service_orders (id, "workshopId", "clientId", "createdById",
      "orderNumber", "updatedAt", "updatedById")
      VALUES (gen_random_uuid(), workshop_a, client_a, user_a,
        'cross-updater', now(), user_b);
    RAISE EXCEPTION USING ERRCODE = 'P0001', MESSAGE = 'Cross-workshop order updater was accepted';
  EXCEPTION WHEN foreign_key_violation THEN
    NULL;
  END;

  BEGIN
    INSERT INTO order_items (id, "workshopId", "serviceOrderId", model,
      quantity, "unitPrice", subtotal, "updatedAt")
      VALUES (gen_random_uuid(), workshop_b, order_a, 'Cross-workshop item',
        1.000, 10.00, 10.00, now());
    RAISE EXCEPTION USING ERRCODE = 'P0001', MESSAGE = 'Cross-workshop item was accepted';
  EXCEPTION WHEN foreign_key_violation THEN
    NULL;
  END;

  BEGIN
    INSERT INTO order_documents (id, "workshopId", "serviceOrderId", "storageKey",
      "originalFilename", "mimeType", "fileSize", "documentType", "updatedAt")
      VALUES (gen_random_uuid(), workshop_b, order_a, 'private/test', 'test.pdf',
        'application/pdf', 1, 'PDF', now());
    RAISE EXCEPTION USING ERRCODE = 'P0001', MESSAGE = 'Cross-workshop document was accepted';
  EXCEPTION WHEN foreign_key_violation THEN
    NULL;
  END;

  BEGIN
    INSERT INTO audit_logs (id, "workshopId", "actorId", action, "entityType")
      VALUES (gen_random_uuid(), workshop_a, user_b, 'UPDATE', 'ServiceOrder');
    RAISE EXCEPTION USING ERRCODE = 'P0001', MESSAGE = 'Non-member audit actor was accepted';
  EXCEPTION WHEN foreign_key_violation THEN
    NULL;
  END;

  DELETE FROM service_orders WHERE id = order_a;
  DELETE FROM clients WHERE id IN (client_a, client_b);
  DELETE FROM workshops WHERE id IN (workshop_a, workshop_b);
  DELETE FROM users WHERE id IN (user_a, user_b);
END
$constraint_test$;
`;

async function main() {
  console.log(
    `Running PostgreSQL constraint checks against isolated local database "${target.databaseName}" on host "${target.host}".`,
  );
  try {
    await prisma.$executeRawUnsafe(checkConstraintsSql);
    console.log("PostgreSQL tenant and email constraints passed.");
  } catch (error) {
    console.error("PostgreSQL constraint integration check failed.", error);
    process.exitCode = 1;
  } finally {
    await prisma.$disconnect();
  }
}

void main();
