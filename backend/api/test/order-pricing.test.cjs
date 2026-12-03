const assert = require("node:assert/strict");
const { test } = require("node:test");
const { BadRequestException } = require("@nestjs/common");
const { OrderPricingService } = require("../dist/orders/order-pricing.service");

const pricing = new OrderPricingService();

test("calcula subtotal y lineas con Decimal y redondeo monetario", () => {
  const result = pricing.calculate([
    { quantity: "2.500", unitPrice: "10.20" },
    { quantity: "1.000", unitPrice: "3.15" },
  ]);

  assert.equal(result.lineTotals[0].toFixed(2), "25.50");
  assert.equal(result.lineTotals[1].toFixed(2), "3.15");
  assert.equal(result.subtotal.toFixed(2), "28.65");
});

test("redondea las líneas a dos decimales con HALF_UP", () => {
  const result = pricing.calculate([{ quantity: "0.010", unitPrice: "0.50" }]);
  assert.equal(result.lineTotals[0].toFixed(2), "0.01");
});

test("rechaza entradas fuera de escala y subtotales vacíos", () => {
  assert.throws(() => pricing.calculate([]), BadRequestException);
  assert.throws(
    () => pricing.calculate([{ quantity: "1.0001", unitPrice: "1.00" }]),
    BadRequestException,
  );
  assert.throws(
    () => pricing.calculate([{ quantity: "1.000", unitPrice: "1.001" }]),
    BadRequestException,
  );
  assert.throws(
    () => pricing.calculate([{ quantity: "1e2", unitPrice: "1.00" }]),
    BadRequestException,
  );
});
