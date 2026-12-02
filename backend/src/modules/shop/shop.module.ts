import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';

import {
  ShoppingItem,
  ShopOrder,
  Wardrobe,
  WardrobeItem,
  WishlistItem,
} from '../../database/entities';
import { StylistModule } from '../stylist/stylist.module';
import { ShopController } from './shop.controller';
import { OrdersService } from './orders.service';
import { ShopService } from './shop.service';

@Module({
  imports: [
    TypeOrmModule.forFeature([WardrobeItem, Wardrobe, ShoppingItem, WishlistItem, ShopOrder]),
    StylistModule,
  ],
  controllers: [ShopController],
  providers: [ShopService, OrdersService],
})
export class ShopModule {}
