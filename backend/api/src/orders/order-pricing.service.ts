import { BadRequestException, Injectable } from "@nestjs/common";
import { Prisma } from "@prisma/client";

export interface OrderLinePriceInput {
  /** Decimal strings preserve precision across the Flutter/JSON boundary. */
  quantity: string;
  unitPrice: string;
}

export interface CalculatedOrderPrices {
  lineTotals: Prisma.Decimal[];
  subtotal: Prisma.Decimal;
}

const QUANTITY_LIMIT = new Prisma.Decimal("1000000000");
const MONEY_LIMIT = new Prisma.Decimal("10000000000");
const DECIMAL_TEXT = /^\d+(?:\.\d+)?$/;

@Injectable()
export class OrderPricingService {
  calculate(lines: readonly OrderLinePriceInput[]): CalculatedOrderPrices {
    if (lines.length === 0) {
      throw new BadRequestException(
        "La orden debe incluir al menos una línea.",
      );
    }

    const lineTotals = lines.map((line) => {
      const quantity = this.parseDecimal(line.quantity, "quantity");
      const unitPrice = this.parseDecimal(line.unitPrice, "unitPrice");

      if (
        quantity.lte(0) ||
        quantity.gte(QUANTITY_LIMIT) ||
        quantity.decimalPlaces() > 3
      ) {
        throw new BadRequestException(
          "La cantidad debe ser positiva y tener como máximo 3 decimales.",
        );
      }

      if (
        unitPrice.lt(0) ||
        unitPrice.gte(MONEY_LIMIT) ||
        unitPrice.decimalPlaces() > 2
      ) {
        throw new BadRequestException(
          "El precio unitario debe ser no negativo y tener como máximo 2 decimales.",
        );
      }

      const lineTotal = quantity
        .mul(unitPrice)
        .toDecimalPlaces(2, Prisma.Decimal.ROUND_HALF_UP);

      if (lineTotal.gte(MONEY_LIMIT)) {
        throw new BadRequestException(
          "El importe de una línea excede NUMERIC(12,2).",
        );
      }

      return lineTotal;
    });

    const subtotal = lineTotals.reduce(
      (total, lineTotal) => total.plus(lineTotal),
      new Prisma.Decimal(0),
    );

    if (subtotal.gte(MONEY_LIMIT)) {
      throw new BadRequestException("El subtotal excede NUMERIC(12,2).");
    }

    return { lineTotals, subtotal };
  }

  private parseDecimal(value: string, field: string): Prisma.Decimal {
    if (typeof value !== "string" || !DECIMAL_TEXT.test(value)) {
      throw new BadRequestException(
        `${field} debe ser una cadena decimal válida.`,
      );
    }

    try {
      return new Prisma.Decimal(value);
    } catch {
      throw new BadRequestException(
        `${field} debe ser una cadena decimal válida.`,
      );
    }
  }
}
