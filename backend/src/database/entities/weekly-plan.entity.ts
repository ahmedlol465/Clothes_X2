import {
  Column,
  CreateDateColumn,
  Entity,
  Index,
  JoinColumn,
  ManyToOne,
  PrimaryGeneratedColumn,
} from 'typeorm';

import { User } from './identity.entity';

/**
 * Weekly plan — a user-owned, regenerated 7-day outfit plan.
 *
 * Every row belongs to exactly one user through `userId`. POST
 * /planner/weekly replaces that user's 7 rows in a single transaction
 * (DELETE + INSERT). Stored as a dedicated table (not a JSON blob) so
 * individual days can be queried and replaced atomically.
 *
 * Deleting the owning user cascades to their weekly plan rows.
 */
@Entity('weekly_plans')
export class WeeklyPlan {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Index('IDX_weekly_plans_userId')
  @Column({ type: 'varchar', length: 36 })
  userId: string;

  @ManyToOne(() => User, { onDelete: 'CASCADE' })
  @JoinColumn({
    name: 'userId',
    foreignKeyConstraintName: 'FK_weekly_plans_userId',
  })
  user: User;

  @Column()
  weekday: string;

  @Column({ length: 10, nullable: true })
  date: string | null;

  @Column({ length: 160 })
  occasion: string;

  @Column({ length: 200 })
  outfitName: string;

  @Column({ length: 255, nullable: true })
  image: string | null;

  @Column({ nullable: true })
  outfitId: string | null;

  @Column({ default: false })
  isToday: boolean;

  @CreateDateColumn()
  createdAt: Date;
}
