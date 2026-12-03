import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from "@nestjs/common";
import { PaymentStatus, Prisma } from "@prisma/client";
import { DatabaseService } from "../database/database.service";
import { OrderPricingService } from "../orders/order-pricing.service";
import { CreateServiceOrderDto } from "./dto/create-service-order.dto";
import { ListServiceOrdersQueryDto } from "./dto/list-service-orders-query.dto";
import { UpdatePaymentStatusDto } from "./dto/update-payment-status.dto";
import { UpdateServiceOrderDto } from "./dto/update-service-order.dto";

const orderInclude = {
  client: true,
  items: { orderBy: { createdAt: "asc" as const } },
};

@Injectable()
export class ServiceOrdersService {
  constructor(
    private readonly database: DatabaseService,
    private readonly pricing: OrderPricingService,
  ) {}

  async create(workshopId: string, userId: string, dto: CreateServiceOrderDto) {
    const calculated = this.pricing.calculate(dto.items);
    try {
      return await this.database.$transaction(async (transaction) => {
        const client = await transaction.client.findFirst({
          where: {
            id: dto.clientId,
            workshopId,
            deletedAt: null,
          },
          select: { id: true },
        });
        if (!client) throw new NotFoundException("Cliente no encontrado.");

        const order = await transaction.serviceOrder.create({
          data: {
            workshopId,
            clientId: client.id,
            createdById: userId,
            orderNumber: dto.orderNumber,
            notes: dto.notes,
            orderDate: dto.orderDate ? new Date(dto.orderDate) : undefined,
            subtotal: calculated.subtotal,
          },
        });
        await transaction.orderItem.createMany({
          data: dto.items.map((item, index) => ({
            workshopId,
            serviceOrderId: order.id,
            model: item.model,
            quantity: new Prisma.Decimal(item.quantity),
            unitPrice: new Prisma.Decimal(item.unitPrice),
            subtotal: calculated.lineTotals[index],
          })),
        });

        return transaction.serviceOrder.findFirst({
          where: { id: order.id, workshopId, deletedAt: null },
          include: orderInclude,
        });
      });
    } catch (error) {
      this.throwForDuplicateOrderNumber(error);
      throw error;
    }
  }

  async list(workshopId: string, query: ListServiceOrdersQueryDto) {
    if (
      query.startDate &&
      query.endDate &&
      new Date(query.startDate) > new Date(query.endDate)
    ) {
      throw new BadRequestException(
        "startDate no puede ser posterior a endDate.",
      );
    }
    let orderDateFilter: Prisma.DateTimeFilter<"ServiceOrder"> | undefined;
    if (query.startDate || query.endDate) {
      orderDateFilter = {
        ...(query.startDate ? { gte: new Date(query.startDate) } : {}),
      };
      if (query.endDate) {
        const endDate = new Date(query.endDate);
        if (/^\d{4}-\d{2}-\d{2}$/.test(query.endDate)) {
          endDate.setUTCDate(endDate.getUTCDate() + 1);
          orderDateFilter.lt = endDate;
        } else {
          orderDateFilter.lte = endDate;
        }
      }
    }
    const where: Prisma.ServiceOrderWhereInput = {
      workshopId,
      deletedAt: null,
      ...(query.clientId ? { clientId: query.clientId } : {}),
      ...(query.paymentStatus ? { paymentStatus: query.paymentStatus } : {}),
      ...(orderDateFilter ? { orderDate: orderDateFilter } : {}),
      ...(query.q
        ? {
            OR: [
              { orderNumber: { contains: query.q, mode: "insensitive" } },
              { client: { name: { contains: query.q, mode: "insensitive" } } },
              { client: { phone: { contains: query.q, mode: "insensitive" } } },
              {
                client: {
                  document: { contains: query.q, mode: "insensitive" },
                },
              },
            ],
          }
        : {}),
    };
    const [items, total] = await this.database.$transaction([
      this.database.serviceOrder.findMany({
        where,
        include: orderInclude,
        orderBy: [{ orderDate: "desc" }, { id: "desc" }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
      }),
      this.database.serviceOrder.count({ where }),
    ]);

    return {
      items,
      page: query.page,
      pageSize: query.pageSize,
      total,
      totalPages: Math.ceil(total / query.pageSize),
    };
  }

  async get(workshopId: string, orderId: string) {
    const order = await this.database.serviceOrder.findFirst({
      where: { id: orderId, workshopId, deletedAt: null },
      include: orderInclude,
    });
    if (!order) throw new NotFoundException("Orden no encontrada.");
    return order;
  }

  async update(
    workshopId: string,
    userId: string,
    orderId: string,
    dto: UpdateServiceOrderDto,
  ) {
    if (Object.keys(dto).length === 0) {
      throw new BadRequestException("Debes proporcionar al menos un campo.");
    }
    const calculated = dto.items
      ? this.pricing.calculate(dto.items)
      : undefined;
    try {
      return await this.database.$transaction(async (transaction) => {
        const existing = await transaction.serviceOrder.findFirst({
          where: { id: orderId, workshopId, deletedAt: null },
          select: { id: true },
        });
        if (!existing) throw new NotFoundException("Orden no encontrada.");

        if (dto.clientId) {
          const client = await transaction.client.findFirst({
            where: { id: dto.clientId, workshopId, deletedAt: null },
            select: { id: true },
          });
          if (!client) throw new NotFoundException("Cliente no encontrado.");
        }

        const changed = await transaction.serviceOrder.updateMany({
          where: { id: orderId, workshopId, deletedAt: null },
          data: {
            ...(dto.clientId ? { clientId: dto.clientId } : {}),
            ...(dto.orderNumber !== undefined
              ? { orderNumber: dto.orderNumber }
              : {}),
            ...(dto.orderDate !== undefined
              ? { orderDate: new Date(dto.orderDate) }
              : {}),
            ...(dto.notes !== undefined ? { notes: dto.notes } : {}),
            ...(calculated ? { subtotal: calculated.subtotal } : {}),
            updatedById: userId,
          },
        });
        if (changed.count !== 1) {
          throw new NotFoundException("Orden no encontrada.");
        }

        if (dto.items && calculated) {
          await transaction.orderItem.deleteMany({
            where: { serviceOrderId: orderId, workshopId },
          });
          await transaction.orderItem.createMany({
            data: dto.items.map((item, index) => ({
              workshopId,
              serviceOrderId: orderId,
              model: item.model,
              quantity: new Prisma.Decimal(item.quantity),
              unitPrice: new Prisma.Decimal(item.unitPrice),
              subtotal: calculated.lineTotals[index],
            })),
          });
        }

        return transaction.serviceOrder.findFirst({
          where: { id: orderId, workshopId, deletedAt: null },
          include: orderInclude,
        });
      });
    } catch (error) {
      this.throwForDuplicateOrderNumber(error);
      throw error;
    }
  }

  async updatePaymentStatus(
    workshopId: string,
    userId: string,
    orderId: string,
    dto: UpdatePaymentStatusDto,
  ) {
    const order = await this.database.serviceOrder.findFirst({
      where: { id: orderId, workshopId, deletedAt: null },
      select: { id: true },
    });
    if (!order) throw new NotFoundException("Orden no encontrada.");

    await this.database.serviceOrder.updateMany({
      where: { id: orderId, workshopId, deletedAt: null },
      data: {
        paymentStatus: dto.paymentStatus,
        paidAt: dto.paymentStatus === PaymentStatus.PAID ? new Date() : null,
        updatedById: userId,
      },
    });
    return this.get(workshopId, orderId);
  }

  async remove(workshopId: string, userId: string, orderId: string) {
    const deletedAt = new Date();
    const result = await this.database.serviceOrder.updateMany({
      where: { id: orderId, workshopId, deletedAt: null },
      data: { deletedAt, updatedById: userId },
    });
    if (result.count !== 1) {
      throw new NotFoundException("Orden no encontrada.");
    }
    return { id: orderId, deletedAt };
  }

  private throwForDuplicateOrderNumber(error: unknown): void {
    if (
      error instanceof Prisma.PrismaClientKnownRequestError &&
      error.code === "P2002"
    ) {
      throw new ConflictException(
        "Ya existe una orden con ese número en este taller.",
      );
    }
  }
}
