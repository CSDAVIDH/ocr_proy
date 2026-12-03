import { NestFactory } from "@nestjs/core";
import { Logger, ValidationPipe } from "@nestjs/common";

const localWebOrigins = [
  "http://localhost:5000",
  "http://127.0.0.1:5000",
  "http://localhost:8080",
];

function getCorsOrigins(): string[] {
  const configuredOrigins = process.env.CORS_ORIGINS?.split(",")
    .map((origin) => origin.trim())
    .filter(Boolean);
  const origins = configuredOrigins?.length
    ? configuredOrigins
    : localWebOrigins;

  for (const origin of origins) {
    let parsedOrigin: URL;
    try {
      parsedOrigin = new URL(origin);
    } catch {
      throw new Error("CORS_ORIGINS debe contener orígenes HTTP(S) exactos.");
    }

    if (
      parsedOrigin.origin !== origin ||
      !["http:", "https:"].includes(parsedOrigin.protocol) ||
      (parsedOrigin.protocol === "http:" &&
        !["localhost", "127.0.0.1"].includes(parsedOrigin.hostname))
    ) {
      throw new Error(
        "CORS_ORIGINS debe usar HTTPS; HTTP solo se permite para localhost.",
      );
    }
  }

  return origins;
}

async function bootstrap(): Promise<void> {
  const { AppModule } = await import("./app.module");
  const app = await NestFactory.create(AppModule);
  app.setGlobalPrefix("api");
  app.enableCors({
    origin: getCorsOrigins(),
    methods: ["GET", "POST", "PATCH", "PUT", "DELETE", "OPTIONS"],
    allowedHeaders: ["Authorization", "Content-Type"],
    credentials: false,
    optionsSuccessStatus: 204,
  });
  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
    }),
  );
  app.enableShutdownHooks();
  await app.listen(process.env.PORT ?? 3000);
}

void bootstrap().catch(() => {
  Logger.error(
    "No se pudo iniciar la API. Verifica DATABASE_URL, JWT_ACCESS_SECRET y PostgreSQL.",
    "Bootstrap",
  );
  process.exitCode = 1;
});
