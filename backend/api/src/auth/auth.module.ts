import { Module } from "@nestjs/common";
import { JwtModule } from "@nestjs/jwt";
import { AuthController } from "./auth.controller";
import { AuthService } from "./auth.service";
import { JwtAuthGuard } from "./jwt-auth.guard";

@Module({
  imports: [
    JwtModule.registerAsync({
      useFactory: () => {
        const secret = process.env.JWT_ACCESS_SECRET;
        if (!secret || Buffer.byteLength(secret, "utf8") < 32) {
          throw new Error("JWT_ACCESS_SECRET must contain at least 32 bytes.");
        }

        return {
          secret,
          signOptions: {
            expiresIn: 900,
            algorithm: "HS256",
            issuer: "confeccion-api",
            audience: "confeccion-mobile",
          },
          verifyOptions: {
            algorithms: ["HS256"],
            issuer: "confeccion-api",
            audience: "confeccion-mobile",
          },
        };
      },
    }),
  ],
  controllers: [AuthController],
  providers: [AuthService, JwtAuthGuard],
  exports: [JwtAuthGuard, JwtModule],
})
export class AuthModule {}
