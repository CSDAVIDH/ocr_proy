import { Module } from "@nestjs/common";
import { AuthModule } from "../auth/auth.module";
import { OrderPricingService } from "../orders/order-pricing.service";
import { ServiceOrdersController } from "./service-orders.controller";
import { ServiceOrdersService } from "./service-orders.service";

@Module({
  imports: [AuthModule],
  controllers: [ServiceOrdersController],
  providers: [ServiceOrdersService, OrderPricingService],
})
export class ServiceOrdersModule {}
