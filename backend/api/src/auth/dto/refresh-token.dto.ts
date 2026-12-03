import { Matches } from "class-validator";

export class RefreshTokenDto {
  @Matches(/^[A-Za-z0-9_-]{43}$/)
  refreshToken!: string;
}
