import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';

import {
  ShoppingItem,
  ShopOrder,
  Wardrobe,
  WardrobeItem,
  WishlistItem,
} from '../../database/entities';
import { ShopController } from './shop.controller';
import { OrdersService } from './orders.service';
import { ShopService } from './shop.service';

@Module({
  imports: [
    TypeOrmModule.forFeature([WardrobeItem, Wardrobe, ShoppingItem, WishlistItem, ShopOrder]),
  ],
  controllers: [ShopController],
  providers: [ShopService, OrdersService],
})
export class ShopModule {}
