import { Transform } from "class-transformer";
import { IsString, Matches, MaxLength, MinLength } from "class-validator";

const DECIMAL_STRING = /^\d+(?:\.\d+)?$/;

export class ServiceOrderItemDto {
  @Transform(({ value }) => (typeof value === "string" ? value.trim() : value))
  @IsString()
  @MinLength(1)
  @MaxLength(240)
  model!: string;

  @IsString()
  @Matches(DECIMAL_STRING)
  quantity!: string;

  @IsString()
  @Matches(DECIMAL_STRING)
  unitPrice!: string;
}
