const assert = require("node:assert/strict");
const { after, test } = require("node:test");
const { Test } = require("@nestjs/testing");
process.env.JWT_ACCESS_SECRET ??=
  "test-only-jwt-secret-not-for-production-123456789";
const { AppModule } = require("../dist/app.module");
const { DatabaseService } = require("../dist/database/database.service");

let app;
let databaseAvailable = true;
let healthQueryCount = 0;

after(async () => {
  if (app) await app.close();
});

test("health comprueba PostgreSQL y reporta indisponibilidad", async () => {
  const moduleRef = await Test.createTestingModule({ imports: [AppModule] })
    .overrideProvider(DatabaseService)
    .useValue({
      $connect: async () => {},
      $disconnect: async () => {},
      $queryRaw: async () => {
        healthQueryCount += 1;
        if (!databaseAvailable) throw new Error("database unavailable");
        return [{ "?column?": 1 }];
      },
    })
    .compile();

  app = moduleRef.createNestApplication({ logger: false });
  app.setGlobalPrefix("api");
  await app.listen(0, "127.0.0.1");

  const address = app.getHttpServer().address();
  const baseUrl = `http://127.0.0.1:${address.port}`;
  const response = await fetch(`${baseUrl}/api/v1/health`);

  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), {
    status: "ok",
    database: "available",
  });
  assert.equal(healthQueryCount, 1);

  databaseAvailable = false;
  const unavailable = await fetch(`${baseUrl}/api/v1/health`);
  assert.equal(unavailable.status, 503);
  assert.deepEqual(await unavailable.json(), {
    status: "error",
    database: "unavailable",
  });

  databaseAvailable = true;
  const legacyHealth = await fetch(`${baseUrl}/api/health`);
  assert.equal(legacyHealth.status, 200);
});
