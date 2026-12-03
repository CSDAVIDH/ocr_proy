import { Transform } from "class-transformer";
import {
  IsEmail,
  IsOptional,
  IsString,
  MaxLength,
  MinLength,
  ValidateIf,
} from "class-validator";

const trimOptional = ({ value }: { value: unknown }) =>
  typeof value === "string" ? value.trim() || undefined : value;

export class UpdateClientDto {
  @Transform(({ value }) => (typeof value === "string" ? value.trim() : value))
  @ValidateIf((_object, value) => value !== undefined)
  @IsString()
  @MinLength(1)
  @MaxLength(160)
  name?: string;

  @Transform(trimOptional)
  @IsOptional()
  @IsString()
  @MaxLength(32)
  phone?: string | null;

  @Transform(trimOptional)
  @IsOptional()
  @IsEmail()
  @MaxLength(320)
  email?: string | null;

  @Transform(({ value }) =>
    typeof value === "string" ? value.trim().toUpperCase() || undefined : value,
  )
  @IsOptional()
  @IsString()
  @MaxLength(80)
  document?: string | null;

  @Transform(trimOptional)
  @IsOptional()
  @IsString()
  @MaxLength(500)
  address?: string | null;

  @Transform(trimOptional)
  @IsOptional()
  @IsString()
  @MaxLength(5000)
  notes?: string | null;
}
