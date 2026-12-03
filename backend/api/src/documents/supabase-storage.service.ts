import {
  Injectable,
  Logger,
  ServiceUnavailableException,
} from "@nestjs/common";
import { ConfigService } from "@nestjs/config";

const STORAGE_BUCKET = "service-order-documents";

@Injectable()
export class SupabaseStorageService {
  private readonly logger = new Logger(SupabaseStorageService.name);

  constructor(private readonly config: ConfigService) {}

  async upload(storageKey: string, contents: Buffer, mimeType: string) {
    const { projectUrl, serviceRoleKey } = this.getConfiguration();
    const url = this.objectUrl(projectUrl, storageKey);
    await this.request(url, {
      method: "POST",
      headers: this.headers(serviceRoleKey, {
        "Content-Type": mimeType,
        "x-upsert": "false",
      }),
      body: new Blob([Uint8Array.from(contents).buffer], { type: mimeType }),
    });
  }

  async createSignedUrl(storageKey: string, expiresIn: number) {
    const { projectUrl, serviceRoleKey } = this.getConfiguration();
    const encodedKey = storageKey
      .split("/")
      .map((segment) => encodeURIComponent(segment))
      .join("/");
    const signedUrlEndpoint =
      `${projectUrl}/storage/v1/object/sign/` +
      `${encodeURIComponent(STORAGE_BUCKET)}/${encodedKey}`;
    const response = await this.request(signedUrlEndpoint, {
      method: "POST",
      headers: this.headers(serviceRoleKey, {
        "Content-Type": "application/json",
      }),
      body: JSON.stringify({ expiresIn }),
    });

    let result: { signedURL?: unknown };
    try {
      result = (await response.json()) as { signedURL?: unknown };
    } catch {
      this.logger.error(
        "Supabase Storage returned an invalid signed URL response.",
      );
      throw new ServiceUnavailableException(
        "No se pudo generar el enlace de descarga.",
      );
    }

    if (typeof result.signedURL !== "string" || !result.signedURL) {
      this.logger.error(
        "Supabase Storage response did not contain a signed URL.",
      );
      throw new ServiceUnavailableException(
        "No se pudo generar el enlace de descarga.",
      );
    }

    const signedUrl = this.absoluteSignedUrl(projectUrl, result.signedURL);
    return signedUrl;
  }

  async delete(storageKey: string) {
    const { projectUrl, serviceRoleKey } = this.getConfiguration();
    const url = new URL(
      `storage/v1/object/${encodeURIComponent(STORAGE_BUCKET)}`,
      `${projectUrl}/`,
    );
    await this.request(url.toString(), {
      method: "DELETE",
      headers: this.headers(serviceRoleKey, {
        "Content-Type": "application/json",
      }),
      body: JSON.stringify({ prefixes: [storageKey] }),
    });
  }

  private getConfiguration() {
    const rawProjectUrl = this.config.get<string>("SUPABASE_URL")?.trim();
    const serviceRoleKey = this.config
      .get<string>("SUPABASE_SERVICE_ROLE_KEY")
      ?.trim();

    if (!rawProjectUrl || !serviceRoleKey) {
      throw new ServiceUnavailableException(
        "Supabase Storage no está configurado en el servidor.",
      );
    }

    let projectUrl: URL;
    try {
      projectUrl = new URL(rawProjectUrl);
    } catch {
      throw new ServiceUnavailableException(
        "La configuración de Supabase Storage no es válida.",
      );
    }

    if (
      !["https:", "http:"].includes(projectUrl.protocol) ||
      projectUrl.username ||
      projectUrl.password ||
      projectUrl.search ||
      projectUrl.hash ||
      (projectUrl.protocol === "http:" &&
        !["localhost", "127.0.0.1"].includes(projectUrl.hostname))
    ) {
      throw new ServiceUnavailableException(
        "La configuración de Supabase Storage no es válida.",
      );
    }

    return {
      projectUrl: projectUrl.toString().replace(/\/$/, ""),
      serviceRoleKey,
    };
  }

  private objectUrl(projectUrl: string, storageKey: string) {
    const encodedKey = storageKey
      .split("/")
      .map((segment) => encodeURIComponent(segment))
      .join("/");
    return `${projectUrl}/storage/v1/object/${encodeURIComponent(STORAGE_BUCKET)}/${encodedKey}`;
  }

  private headers(serviceRoleKey: string, additional: Record<string, string>) {
    return {
      apikey: serviceRoleKey,
      Authorization: `Bearer ${serviceRoleKey}`,
      ...additional,
    };
  }

  private async request(url: string, init: RequestInit) {
    let response: Response;
    try {
      response = await fetch(url, {
        ...init,
        signal: AbortSignal.timeout(10_000),
      });
    } catch {
      this.logger.error(
        "Supabase Storage request failed before receiving a response.",
      );
      throw new ServiceUnavailableException(
        "El almacenamiento de documentos no está disponible.",
      );
    }

    if (!response.ok) {
      this.logger.error(
        `Supabase Storage request failed with HTTP ${response.status}.`,
      );
      throw new ServiceUnavailableException(
        "El almacenamiento de documentos no está disponible.",
      );
    }
    return response;
  }

  private absoluteSignedUrl(projectUrl: string, signedUrl: string) {
    const relative = signedUrl.replace(/^\/+/, "");
    const path = relative.startsWith("storage/v1/")
      ? relative
      : `storage/v1/${relative}`;
    let resolved: URL;
    try {
      resolved = new URL(
        /^https?:\/\//i.test(signedUrl) ? signedUrl : path,
        `${projectUrl}/`,
      );
    } catch {
      throw new ServiceUnavailableException(
        "Supabase Storage devolvió un enlace inválido.",
      );
    }
    if (resolved.origin !== new URL(projectUrl).origin) {
      throw new ServiceUnavailableException(
        "Supabase Storage devolvió un enlace inválido.",
      );
    }
    return resolved.toString();
  }
}
