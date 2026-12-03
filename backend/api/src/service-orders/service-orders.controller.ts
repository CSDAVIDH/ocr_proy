import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
  Req,
  UseGuards,
} from "@nestjs/common";
import { Request } from "express";
import { AuthenticatedRequestUser } from "../auth/auth.types";
import { JwtAuthGuard } from "../auth/jwt-auth.guard";
import { CreateServiceOrderDto } from "./dto/create-service-order.dto";
import { ListServiceOrdersQueryDto } from "./dto/list-service-orders-query.dto";
import { UpdatePaymentStatusDto } from "./dto/update-payment-status.dto";
import { UpdateServiceOrderDto } from "./dto/update-service-order.dto";
import { ServiceOrdersService } from "./service-orders.service";

type AuthenticatedRequest = Request & { user: AuthenticatedRequestUser };

@UseGuards(JwtAuthGuard)
@Controller("v1/service-orders")
export class ServiceOrdersController {
  constructor(private readonly orders: ServiceOrdersService) {}

  @Post()
  create(
    @Req() request: AuthenticatedRequest,
    @Body() dto: CreateServiceOrderDto,
  ) {
    return this.orders.create(
      request.user.workshopId,
      request.user.userId,
      dto,
    );
  }

  @Get()
  list(
    @Req() request: AuthenticatedRequest,
    @Query() query: ListServiceOrdersQueryDto,
  ) {
    return this.orders.list(request.user.workshopId, query);
  }

  @Get(":id")
  get(
    @Req() request: AuthenticatedRequest,
    @Param("id", ParseUUIDPipe) orderId: string,
  ) {
    return this.orders.get(request.user.workshopId, orderId);
  }

  @Patch(":id/payment")
  updatePaymentStatus(
    @Req() request: AuthenticatedRequest,
    @Param("id", ParseUUIDPipe) orderId: string,
    @Body() dto: UpdatePaymentStatusDto,
  ) {
    return this.orders.updatePaymentStatus(
      request.user.workshopId,
      request.user.userId,
      orderId,
      dto,
    );
  }

  @Patch(":id")
  update(
    @Req() request: AuthenticatedRequest,
    @Param("id", ParseUUIDPipe) orderId: string,
    @Body() dto: UpdateServiceOrderDto,
  ) {
    return this.orders.update(
      request.user.workshopId,
      request.user.userId,
      orderId,
      dto,
    );
  }

  @Delete(":id")
  remove(
    @Req() request: AuthenticatedRequest,
    @Param("id", ParseUUIDPipe) orderId: string,
  ) {
    return this.orders.remove(
      request.user.workshopId,
      request.user.userId,
      orderId,
    );
  }
}
