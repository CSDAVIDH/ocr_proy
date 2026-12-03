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
import { CreateClientDto } from "./dto/create-client.dto";
import { ListClientsQueryDto } from "./dto/list-clients-query.dto";
import { UpdateClientDto } from "./dto/update-client.dto";
import { ClientsService } from "./clients.service";

type AuthenticatedRequest = Request & { user: AuthenticatedRequestUser };

@UseGuards(JwtAuthGuard)
@Controller("v1/clients")
export class ClientsController {
  constructor(private readonly clients: ClientsService) {}

  @Post()
  create(@Req() request: AuthenticatedRequest, @Body() dto: CreateClientDto) {
    return this.clients.create(request.user.workshopId, dto);
  }

  @Get()
  list(
    @Req() request: AuthenticatedRequest,
    @Query() query: ListClientsQueryDto,
  ) {
    return this.clients.list(request.user.workshopId, query);
  }

  @Get(":id")
  get(
    @Req() request: AuthenticatedRequest,
    @Param("id", ParseUUIDPipe) clientId: string,
  ) {
    return this.clients.get(request.user.workshopId, clientId);
  }

  @Patch(":id")
  update(
    @Req() request: AuthenticatedRequest,
    @Param("id", ParseUUIDPipe) clientId: string,
    @Body() dto: UpdateClientDto,
  ) {
    return this.clients.update(request.user.workshopId, clientId, dto);
  }

  @Delete(":id")
  remove(
    @Req() request: AuthenticatedRequest,
    @Param("id", ParseUUIDPipe) clientId: string,
  ) {
    return this.clients.remove(request.user.workshopId, clientId);
  }
}
