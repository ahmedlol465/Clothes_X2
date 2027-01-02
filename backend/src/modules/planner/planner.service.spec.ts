jest.mock('../../common/legacy/legacy-modules', () => ({
  aiEngine: { generateOutfits: jest.fn() },
}));
jest.mock('../stylist/stylist.service', () => ({ StylistService: class {} }));
jest.mock('../stylist/services/context.service', () => ({
  StylistContextService: class {},
}));

import { aiEngine } from '../../common/legacy/legacy-modules';

import { PlannerService } from './planner.service';

const WEEKDAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const USER_ID = 'user-1';

function createHarness() {
  const txRepo = {
    delete: jest.fn(),
    save: jest.fn(),
    find: jest.fn(),
  };
  const manager = { getRepository: jest.fn(() => txRepo) };
  const planRepo = {
    find: jest.fn(),
    query: jest.fn(),
    manager: { transaction: jest.fn() },
  };
  const wardrobeRepo = {
    findOne: jest.fn().mockResolvedValue({ id: 'wardrobe-1' }),
  };
  const itemRepo = { find: jest.fn().mockResolvedValue([]) };
  const stylist = { resolveWeather: jest.fn().mockResolvedValue({ tempC: 20 }) };
  const contextService = { styleProfile: jest.fn().mockResolvedValue({}) };

  const service = new PlannerService(
    {} as any,
    {} as any,
    planRepo as any,
    itemRepo as any,
    wardrobeRepo as any,
    {} as any,
    stylist as any,
    contextService as any,
  );

  return {
    service,
    planRepo,
    txRepo,
    manager,
    wardrobeRepo,
    itemRepo,
    stylist,
    contextService,
  };
}

describe('PlannerService', () => {
  beforeEach(() => {
    (aiEngine.generateOutfits as jest.Mock).mockReset();
  });

  describe('week', () => {
    it('reads only the authenticated user plans and keeps weekday order', async () => {
      const harness = createHarness();
      const plans = [
        { id: 'p3', userId: USER_ID, weekday: 'Fri' },
        { id: 'p1', userId: USER_ID, weekday: 'Mon' },
        { id: 'p2', userId: USER_ID, weekday: 'Wed' },
      ];
      harness.planRepo.find.mockResolvedValue(plans);

      const result = await harness.service.week(USER_ID);

      expect(harness.planRepo.find).toHaveBeenCalledWith({
        where: { userId: USER_ID },
        order: { createdAt: 'ASC' },
      });
      // The week view also carries a display date and isToday flag.
      expect(result).toEqual({
        week: [
          expect.objectContaining({ id: 'p1', userId: USER_ID, weekday: 'Mon' }),
          expect.objectContaining({ id: 'p2', userId: USER_ID, weekday: 'Wed' }),
          expect.objectContaining({ id: 'p3', userId: USER_ID, weekday: 'Fri' }),
        ],
      });
    });
  });

  describe('regenerateWeek', () => {
    it('deletes only the current user plans, inserts 7 owned rows, and reads back user-scoped', async () => {
      const harness = createHarness();
      (aiEngine.generateOutfits as jest.Mock).mockReturnValue([
        {
          id: 'outfit-1',
          name: 'Sharp Layered Look',
          image: 'look-1.jpg',
          itemIds: ['a', 'b', 'c'],
          pieces: ['Navy Blazer', 'Grey Trousers', 'Brown Loafers'],
        },
      ]);
      // The user's own labels for two of the days: a re-plan re-picks the
      // outfit, it does not rewrite what the day is for.
      harness.planRepo.find.mockResolvedValue([
        { weekday: 'Mon', occasion: 'Team Project Presentation' },
        { weekday: 'Tue', occasion: 'Group Study' },
      ]);

      const events: string[] = [];
      harness.planRepo.manager.transaction.mockImplementation(async (callback) => {
        events.push('begin');
        const result = await callback(harness.manager);
        events.push('end');
        return result;
      });
      harness.txRepo.delete.mockImplementation(async () => {
        events.push('delete');
        return { affected: 1 };
      });
      harness.txRepo.save.mockImplementation(async (rows) => {
        events.push('save');
        return rows;
      });
      harness.txRepo.find.mockImplementation(async () => {
        events.push('find');
        return [...harness.txRepo.save.mock.calls[0][0]].reverse();
      });

      const result = await harness.service.regenerateWeek(USER_ID, {
        occasion: 'work',
        userId: 'attacker-user',
      });

      expect(harness.planRepo.query).not.toHaveBeenCalled();
      // One pre-read of THIS user's rows so their occasions survive, then the
      // scoped read-back inside the transaction.
      expect(harness.planRepo.find).toHaveBeenCalledTimes(1);
      expect(harness.planRepo.find).toHaveBeenCalledWith({
        where: { userId: USER_ID },
      });
      expect(harness.planRepo.manager.transaction).toHaveBeenCalledTimes(1);
      expect(harness.manager.getRepository).toHaveBeenCalledTimes(1);

      expect(harness.txRepo.delete).toHaveBeenCalledWith({ userId: USER_ID });
      expect(harness.txRepo.save).toHaveBeenCalledTimes(1);

      const rows = harness.txRepo.save.mock.calls[0][0];
      expect(rows).toHaveLength(7);
      expect(rows.map((row) => row.weekday)).toEqual(WEEKDAYS);
      expect(rows.every((row) => row.userId === USER_ID)).toBe(true);
      expect(rows.every((row) => typeof row.id === 'string' && row.id)).toBe(true);
      expect(rows[0].occasion).toBe('Team Project Presentation');
      expect(rows[1].occasion).toBe('Group Study');
      expect(rows[2].occasion).toBe('Casual');
      // Named from the garments, and each day differs from the ones before it
      // instead of seven days of the engine's one label.
      expect(rows[0].outfitName).toBe('Navy Blazer and Grey Trousers');
      expect(rows[1].outfitName).toBe('Navy Blazer and Brown Loafers');
      expect(new Set(rows.map((row) => row.outfitName)).size).toBeGreaterThan(1);

      expect(harness.txRepo.find).toHaveBeenCalledWith({
        where: { userId: USER_ID },
        order: { createdAt: 'ASC' },
      });
      expect(events).toEqual(['begin', 'delete', 'save', 'find', 'end']);
      expect(result.week.map((row) => row.weekday)).toEqual(WEEKDAYS);
    });

    it('rejects when saving fails and never returns a successful week', async () => {
      const harness = createHarness();
      (aiEngine.generateOutfits as jest.Mock).mockReturnValue([
        { id: 'outfit-1', name: 'Look 1', image: 'look-1.jpg' },
      ]);
      harness.planRepo.manager.transaction.mockImplementation(async (callback) =>
        callback(harness.manager),
      );
      harness.planRepo.find.mockResolvedValue([]);
      harness.txRepo.delete.mockResolvedValue({ affected: 1 });
      harness.txRepo.save.mockRejectedValue(new Error('save failed'));
      harness.txRepo.find.mockResolvedValue([]);

      await expect(harness.service.regenerateWeek(USER_ID, {})).rejects.toThrow('save failed');

      expect(harness.planRepo.manager.transaction).toHaveBeenCalledTimes(1);
      expect(harness.txRepo.delete).toHaveBeenCalledWith({ userId: USER_ID });
      expect(harness.txRepo.find).not.toHaveBeenCalled();
    });
  });
});
