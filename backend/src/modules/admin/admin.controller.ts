import { Body, Controller, Delete, Get, Param, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';

import { Roles } from '../../common/decorators/auth.decorators';
import { RolesGuard } from '../../common/guards/roles.guard';
import { UserRole } from '../../common/vocabularies';
import { AdminService } from './admin.service';
import { AdminProductDto, UpdateAdminProductDto } from './dto/product.dto';

@ApiTags('Admin')
@ApiBearerAuth()
@UseGuards(RolesGuard)
@Controller('admin')
export class AdminController {
  constructor(private readonly admin: AdminService) {}

  @Get('dashboard')
  @Roles(UserRole.ADMIN)
  dashboard() {
    return this.admin.dashboard();
  }

  @Get('users')
  @Roles(UserRole.ADMIN)
  users() {
    return this.admin.users();
  }

  @Get('ai-performance')
  @Roles(UserRole.ADMIN)
  aiPerformance() {
    return this.admin.aiPerformance();
  }

  @Get('reports')
  @Roles(UserRole.ADMIN)
  reports() {
    return this.admin.reports();
  }

  @Get('system-health')
  @Roles(UserRole.ADMIN)
  systemHealth() {
    return this.admin.systemHealth();
  }

  @Get('orders')
  @Roles(UserRole.ADMIN)
  orders(
    @Query('status') status?: string,
    @Query('store') store?: string,
    @Query('payment') payment?: string,
  ) {
    return this.admin.orders(status, store, payment);
  }

  @Get('products')
  @Roles(UserRole.ADMIN)
  products(@Query() query: Record<string, any>) {
    return this.admin.products(query);
  }

  @Post('products')
  @Roles(UserRole.ADMIN)
  createProduct(@Body() dto: AdminProductDto) {
    return this.admin.createProduct(dto);
  }

  @Patch('products/:id')
  @Roles(UserRole.ADMIN)
  updateProduct(@Param('id') id: string, @Body() dto: UpdateAdminProductDto) {
    return this.admin.updateProduct(id, dto);
  }

  @Delete('products/:id')
  @Roles(UserRole.ADMIN)
  deleteProduct(@Param('id') id: string) {
    return this.admin.deleteProduct(id);
  }

  @Get('customers')
  @Roles(UserRole.ADMIN)
  customers() {
    return this.admin.customers();
  }

  @Get('orders/stats')
  @Roles(UserRole.ADMIN)
  orderStats() {
    return this.admin.orderStats();
  }

  @Get('orders/buy-list')
  @Roles(UserRole.ADMIN)
  buyList() {
    return this.admin.buyList();
  }

  @Get('orders/:id')
  @Roles(UserRole.ADMIN)
  order(@Param('id') id: string) {
    return this.admin.order(id);
  }

  @Patch('orders/:id/status')
  @Roles(UserRole.ADMIN)
  setStatus(@Param('id') id: string, @Body('status') status: string) {
    return this.admin.setOrderStatus(id, `${status ?? ''}`);
  }
}
