import { WorkshopRole } from "@prisma/client";

export interface AccessTokenPayload {
  sub: string;
  workshopId: string;
  role: WorkshopRole;
}

export interface AuthenticatedRequestUser extends AccessTokenPayload {
  userId: string;
}
