import { Temporal } from '@js-temporal/polyfill';
import {
  accountingDate,
  type Ledger,
  type Trip,
  type Transaction,
  type Payment,
  type Settlement,
} from './models';
import { amount, add } from './money';
import { day, daySequence, inInterval, instantMs, compareTime, type Interval } from './calendar';

function fail(message: string): never {
  throw new Error(message);
}
function text(value: unknown): value is string {
  return typeof value === 'string' && value.trim().length > 0 && value === value.trim();
}
function uuid(value: unknown): value is string {
  return (
    typeof value === 'string' &&
    /^[\da-f]{8}-[\da-f]{4}-[\da-f]{4}-[\da-f]{4}-[\da-f]{12}$/i.test(value)
  );
}
function date(value: unknown): value is string {
  if (typeof value !== 'string') return false;
  try {
    Temporal.Instant.from(value);
    return true;
  } catch {
    return false;
  }
}
function unique<T>(items: T[], key: (item: T) => unknown) {
  const seen = new Set();
  for (const item of items) {
    const value = key(item);
    if (!uuid(value) || seen.has(value.toLowerCase()))
      fail('Mã bản ghi không hợp lệ hoặc bị trùng.');
    seen.add(value.toLowerCase());
  }
}
export interface Balance {
  expected: bigint;
  received: bigint;
  commissionDue: bigint;
  commissionPaid: bigint;
  receivable: bigint;
  unpaidCommission: bigint;
  mode: 'separate' | 'withheld';
}
export function balance(
  trip: Trip,
  payments: Payment[],
  terms: Settlement[],
  before?: string,
): Balance {
  const mode = terms.find((value) => value.tripId === trip.id)?.mode ?? 'separate';
  const events = payments.filter(
    (value) => value.tripId === trip.id && (!before || compareTime(value.date, before) < 0),
  );
  if (trip.status !== 'completed') {
    if (events.length) fail('Chỉ ghi thanh toán cho chuyến hoàn thành.');
    return {
      expected: 0n,
      received: 0n,
      commissionDue: 0n,
      commissionPaid: 0n,
      receivable: 0n,
      unpaidCommission: 0n,
      mode,
    };
  }
  const gross = add(amount(trip.fare), amount(trip.tip));
  const fee = amount(trip.commission);
  if (mode === 'withheld' && fee > gross)
    fail('Hoa hồng khấu trừ không được vượt giá cước và boa.');
  const expected = mode === 'withheld' ? gross - fee : gross;
  const commissionDue = mode === 'separate' ? fee : 0n;
  let received = 0n,
    commissionPaid = 0n;
  for (const payment of events) {
    if (!date(payment.date) || compareTime(payment.date, accountingDate(trip)) < 0)
      fail('Ngày thanh toán phải từ lúc chuyến hoàn thành trở đi.');
    if (payment.kind === 'payout') received = add(received, amount(payment.amount));
    else {
      if (mode === 'withheld') fail('Hoa hồng đã khấu trừ không ghi trả riêng.');
      commissionPaid = add(commissionPaid, amount(payment.amount));
    }
  }
  if (received > expected || commissionPaid > commissionDue)
    fail('Thanh toán vượt số còn phải thu hoặc phải trả.');
  return {
    expected,
    received,
    commissionDue,
    commissionPaid,
    receivable: expected - received,
    unpaidCommission: commissionDue - commissionPaid,
    mode,
  };
}
export interface Summary {
  revenue: bigint;
  expense: bigint;
  commission: bigint;
  costs: bigint;
  profit: bigint;
  trips: number;
  distance: number;
  hasDistance: boolean;
  tripRevenue: bigint;
  received: bigint;
  spent: bigint;
  cashNet: bigint;
  receivable: bigint;
  unpaidCommission: bigint;
}
export function report(ledger: Ledger, interval?: Interval, vehicleId?: string): Summary {
  if (interval && compareTime(interval.start, interval.end) >= 0)
    fail('Khoảng báo cáo phải có ngày kết thúc sau ngày bắt đầu.');
  const contains = (value: string) => !interval || inInterval(value, interval);
  const result: Summary = {
    revenue: 0n,
    expense: 0n,
    commission: 0n,
    costs: 0n,
    profit: 0n,
    trips: 0,
    distance: 0,
    hasDistance: false,
    tripRevenue: 0n,
    received: 0n,
    spent: 0n,
    cashNet: 0n,
    receivable: 0n,
    unpaidCommission: 0n,
  };
  const trips = ledger.trips
    .filter((value) => !vehicleId || value.vehicleId === vehicleId)
    .sort((a, b) => a.id.localeCompare(b.id));
  const tripIDs = new Set(trips.map((value) => value.id));
  const payments = new Map<string, Payment[]>();
  const terms = new Map(ledger.settlements.map((value) => [value.tripId, value]));
  for (const event of ledger.payments) {
    const events = payments.get(event.tripId) ?? [];
    events.push(event);
    payments.set(event.tripId, events);
  }
  for (const trip of trips) {
    if (trip.status !== 'completed') continue;
    if (contains(accountingDate(trip))) {
      const gross = add(amount(trip.fare), amount(trip.tip));
      result.revenue = add(result.revenue, gross);
      result.tripRevenue = add(result.tripRevenue, gross);
      result.expense = add(result.expense, amount(trip.additionalExpense));
      result.spent = add(result.spent, amount(trip.additionalExpense));
      result.commission = add(result.commission, amount(trip.commission));
      result.trips++;
      if (trip.distance !== null) {
        result.distance += trip.distance;
        result.hasDistance = true;
        if (!Number.isFinite(result.distance)) fail('Tổng quãng đường vượt giới hạn.');
      }
    }
    if (!interval || compareTime(accountingDate(trip), interval.end) < 0) {
      const current = balance(
        trip,
        payments.get(trip.id) ?? [],
        terms.has(trip.id) ? [terms.get(trip.id)!] : [],
        interval?.end,
      );
      result.receivable = add(result.receivable, current.receivable);
      result.unpaidCommission = add(result.unpaidCommission, current.unpaidCommission);
    }
  }
  for (const transaction of ledger.transactions) {
    if ((vehicleId && transaction.vehicleId !== vehicleId) || !contains(transaction.date)) continue;
    if (transaction.kind === 'income') {
      result.revenue = add(result.revenue, amount(transaction.amount));
      result.received = add(result.received, amount(transaction.amount));
    } else {
      result.expense = add(result.expense, amount(transaction.amount));
      result.spent = add(result.spent, amount(transaction.amount));
    }
  }
  for (const payment of ledger.payments) {
    if (!tripIDs.has(payment.tripId) || !contains(payment.date)) continue;
    if (payment.kind === 'payout') result.received = add(result.received, amount(payment.amount));
    else result.spent = add(result.spent, amount(payment.amount));
  }
  result.costs = add(result.expense, result.commission);
  result.profit = result.revenue - result.costs;
  result.cashNet = result.received - result.spent;
  return result;
}
export function validate(unknownLedger: unknown): asserts unknownLedger is Ledger {
  if (!unknownLedger || typeof unknownLedger !== 'object') fail('Không đọc được cấu trúc sổ.');
  const ledger = unknownLedger as Ledger;
  if (
    ledger.schemaVersion !== 1 ||
    ![
      'trips',
      'transactions',
      'categories',
      'payments',
      'settlements',
      'vehicles',
      'deadlines',
    ].every((key) => Array.isArray((ledger as unknown as Record<string, unknown>)[key]))
  )
    fail('Phiên bản hoặc cấu trúc bản sao chưa được hỗ trợ.');
  unique(ledger.trips, (v) => v.id);
  unique(ledger.transactions, (v) => v.id);
  unique(ledger.categories, (v) => v.id);
  unique(ledger.payments, (v) => v.id);
  unique(ledger.vehicles, (v) => v.id);
  unique(ledger.deadlines, (v) => v.id);
  unique(ledger.settlements, (v) => v.tripId);
  const vehicles = new Map(ledger.vehicles.map((v) => [v.id, v]));
  const categories = new Map(ledger.categories.map((v) => [v.id, v]));
  const trips = new Map(ledger.trips.map((v) => [v.id, v]));
  const plates = new Set<string>();
  for (const vehicle of ledger.vehicles) {
    if (
      !text(vehicle.name) ||
      typeof vehicle.plate !== 'string' ||
      vehicle.plate !== vehicle.plate.trim().toUpperCase() ||
      typeof vehicle.archived !== 'boolean'
    )
      fail('Thông tin phương tiện không hợp lệ.');
    amount(vehicle.odometer);
    if (!vehicle.archived && vehicle.plate) {
      if (plates.has(vehicle.plate)) fail('Biển số xe đang dùng bị trùng.');
      plates.add(vehicle.plate);
    }
  }
  for (const category of ledger.categories)
    if (!text(category.name) || !['income', 'expense'].includes(category.kind))
      fail('Danh mục thu chi không hợp lệ.');
  for (const trip of ledger.trips) {
    if (
      !text(trip.start) ||
      !text(trip.destination) ||
      !date(trip.startedAt) ||
      (trip.endedAt !== null && !date(trip.endedAt)) ||
      !['completed', 'pending', 'inProgress', 'cancelled'].includes(trip.status) ||
      !['independent', 'grab', 'be', 'xanhSM', 'other'].includes(trip.platform)
    )
      fail('Hành trình hoặc thời gian chuyến không hợp lệ.');
    if (trip.endedAt && compareTime(trip.endedAt, trip.startedAt) < 0)
      fail('Kết thúc chuyến phải từ lúc khởi hành trở đi.');
    add(amount(trip.fare), amount(trip.tip));
    add(amount(trip.commission), amount(trip.additionalExpense));
    if (
      trip.distance !== null &&
      (typeof trip.distance !== 'number' || !Number.isFinite(trip.distance) || trip.distance < 0)
    )
      fail('Quãng đường phải là số không âm.');
    if (trip.vehicleId !== null && !vehicles.has(trip.vehicleId))
      fail('Không tìm thấy xe của chuyến.');
  }
  const maintenance = new Map<string, Transaction[]>();
  for (const transaction of ledger.transactions) {
    if (
      !text(transaction.title) ||
      !date(transaction.date) ||
      !['income', 'expense'].includes(transaction.kind)
    )
      fail('Nội dung hoặc ngày thu chi không hợp lệ.');
    amount(transaction.amount);
    if (
      transaction.categoryId !== null &&
      categories.get(transaction.categoryId)?.kind !== transaction.kind
    )
      fail('Danh mục phải cùng loại thu hoặc chi.');
    if (transaction.vehicleId !== null && !vehicles.has(transaction.vehicleId))
      fail('Không tìm thấy xe của khoản thu chi.');
    if (transaction.maintenance !== null) {
      if (
        !transaction.vehicleId ||
        transaction.kind !== 'expense' ||
        typeof transaction.maintenance.notes !== 'string'
      )
        fail('Bảo dưỡng phải gắn với một khoản chi của xe.');
      const reading = amount(transaction.maintenance.odometer);
      if (reading > amount(vehicles.get(transaction.vehicleId)!.odometer))
        fail('Chỉ số bảo dưỡng vượt đồng hồ xe.');
      const events = maintenance.get(transaction.vehicleId) ?? [];
      events.push(transaction);
      maintenance.set(transaction.vehicleId, events);
    }
  }
  for (const events of maintenance.values()) {
    events.sort((a, b) => compareTime(a.date, b.date) || a.id.localeCompare(b.id));
    let previous = 0n;
    for (const event of events) {
      const current = amount(event.maintenance!.odometer);
      if (current < previous) fail('Chỉ số km bảo dưỡng không được giảm theo thời gian.');
      previous = current;
    }
  }
  const events = new Map<string, Payment[]>();
  for (const payment of ledger.payments) {
    if (
      !trips.has(payment.tripId) ||
      !['payout', 'commission'].includes(payment.kind) ||
      !date(payment.date)
    )
      fail('Thanh toán không có chuyến hợp lệ.');
    amount(payment.amount);
    const list = events.get(payment.tripId) ?? [];
    list.push(payment);
    events.set(payment.tripId, list);
  }
  const terms = new Map<string, Settlement>();
  for (const term of ledger.settlements) {
    if (!trips.has(term.tripId) || !['separate', 'withheld'].includes(term.mode))
      fail('Điều khoản thanh toán không hợp lệ.');
    terms.set(term.tripId, term);
  }
  for (const trip of ledger.trips)
    balance(trip, events.get(trip.id) ?? [], terms.has(trip.id) ? [terms.get(trip.id)!] : []);
  for (const deadline of ledger.deadlines) {
    if (
      !vehicles.has(deadline.vehicleId) ||
      !text(deadline.title) ||
      !['insurance', 'inspection', 'maintenance', 'registration', 'other'].includes(
        deadline.kind,
      ) ||
      typeof deadline.completed !== 'boolean' ||
      typeof deadline.dueDate !== 'string'
    )
      fail('Hạn phương tiện không hợp lệ.');
    try {
      if (Temporal.PlainDate.from(deadline.dueDate).toString() !== deadline.dueDate)
        throw new Error();
    } catch {
      fail('Ngày hạn xe không hợp lệ.');
    }
  }
  report(ledger);
}
export function saveTrip(ledger: Ledger, trip: Trip): Ledger {
  const original = ledger.trips.find((value) => value.id === trip.id);
  if (
    trip.vehicleId &&
    ledger.vehicles.find((value) => value.id === trip.vehicleId)?.archived &&
    original?.vehicleId !== trip.vehicleId
  )
    fail('Xe đã lưu trữ không nhận chuyến mới.');
  const next = {
    ...ledger,
    trips: [...ledger.trips.filter((value) => value.id !== trip.id), trip],
  };
  validate(next);
  return next;
}
export function saveTransaction(ledger: Ledger, transaction: Transaction): Ledger {
  const original = ledger.transactions.find((value) => value.id === transaction.id);
  if (
    transaction.vehicleId &&
    ledger.vehicles.find((value) => value.id === transaction.vehicleId)?.archived &&
    original?.vehicleId !== transaction.vehicleId
  )
    fail('Xe đã lưu trữ không nhận chi phí mới.');
  let vehicles = ledger.vehicles;
  if (transaction.maintenance && transaction.vehicleId)
    vehicles = vehicles.map((value) =>
      value.id === transaction.vehicleId
        ? {
            ...value,
            odometer:
              amount(value.odometer) > amount(transaction.maintenance!.odometer)
                ? value.odometer
                : transaction.maintenance!.odometer,
          }
        : value,
    );
  const next = {
    ...ledger,
    vehicles,
    transactions: [
      ...ledger.transactions.filter((value) => value.id !== transaction.id),
      transaction,
    ],
  };
  validate(next);
  return next;
}
export function deleteTrip(ledger: Ledger, id: string): Ledger {
  return {
    ...ledger,
    trips: ledger.trips.filter((v) => v.id !== id),
    payments: ledger.payments.filter((v) => v.tripId !== id),
    settlements: ledger.settlements.filter((v) => v.tripId !== id),
  };
}
export function chart(ledger: Ledger, interval: Interval) {
  if (compareTime(interval.start, interval.end) >= 0) fail('Khoảng báo cáo không hợp lệ.');
  const daily = new Map<string, { date: string; revenue: bigint; costs: bigint }>();
  const include = (date: string, revenue: bigint, costs: bigint) => {
    const key = day(date);
    const value = daily.get(key) ?? { date: key, revenue: 0n, costs: 0n };
    value.revenue = add(value.revenue, revenue);
    value.costs = add(value.costs, costs);
    daily.set(key, value);
  };
  for (const trip of ledger.trips)
    if (trip.status === 'completed' && inInterval(accountingDate(trip), interval))
      include(
        accountingDate(trip),
        add(amount(trip.fare), amount(trip.tip)),
        add(amount(trip.commission), amount(trip.additionalExpense)),
      );
  for (const tx of ledger.transactions)
    if (inInterval(tx.date, interval))
      include(
        tx.date,
        tx.kind === 'income' ? amount(tx.amount) : 0n,
        tx.kind === 'expense' ? amount(tx.amount) : 0n,
      );
  const count = Temporal.PlainDate.from(day(interval.start)).until(
    Temporal.PlainDate.from(day(interval.end)),
  ).days;
  const grouped = new Map<string, { date: string; revenue: bigint; costs: bigint }>();
  for (const value of daySequence(interval))
    if (!daily.has(value)) daily.set(value, { date: value, revenue: 0n, costs: 0n });
  for (const value of daily.values()) {
    const date = Temporal.PlainDate.from(value.date);
    const key =
      count <= 31
        ? value.date
        : count <= 366
          ? date.subtract({ days: date.dayOfWeek - 1 }).toString()
          : date.with({ day: 1 }).toString();
    const current = grouped.get(key) ?? { date: key, revenue: 0n, costs: 0n };
    current.revenue = add(current.revenue, value.revenue);
    current.costs = add(current.costs, value.costs);
    grouped.set(key, current);
  }
  return {
    granularity: count <= 31 ? 'ngày' : count <= 366 ? 'tuần' : 'tháng',
    buckets: [...grouped.values()].sort((a, b) => a.date.localeCompare(b.date)),
  };
}
