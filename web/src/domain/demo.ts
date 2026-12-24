import { Temporal } from '@js-temporal/polyfill';
import { emptyLedger, type Ledger, type Trip, type Platform } from './models';
import { nowISO, ZONE } from './calendar';
export function demoLedger(asOf = nowISO()): Ledger {
  const ledger = emptyLedger();
  const today = Temporal.Instant.from(asOf).toZonedDateTimeISO(ZONE).startOfDay();
  const key = (value: number) => `00000000-0000-4000-8000-${value.toString(16).padStart(12, '0')}`;
  ledger.vehicles = [
    {
      id: key(1),
      name: 'Xe mẫu · Toyota Vios',
      plate: 'DEMO-01',
      odometer: '24580',
      archived: false,
    },
  ];
  ledger.categories = [
    { id: key(2), name: 'Nhiên liệu', kind: 'expense' },
    { id: key(3), name: 'Thu nhập khác', kind: 'income' },
  ];
  const fares = [220000, 325000, 180000, 410000, 285000, 360000, 480000];
  for (let index = 0; index < 7; index++) {
    const time = today
      .subtract({ days: 6 - index })
      .add({ hours: 9 })
      .toInstant()
      .toString();
    const trip: Trip = {
      id: key(10 + index),
      start: ['Tân Bình', 'Quận 3', 'Thủ Đức'][index % 3],
      destination: ['Quận 1', 'Sân bay Tân Sơn Nhất', 'Bình Thạnh'][index % 3],
      startedAt: time,
      endedAt: Temporal.Instant.from(time).add({ minutes: 40 }).toString(),
      platform: (['grab', 'be', 'independent'] as Platform[])[index % 3],
      status: 'completed',
      fare: String(fares[index]),
      tip: index % 2 ? '15000' : '0',
      commission: String(fares[index] / 5),
      additionalExpense: index === 6 ? '20000' : '0',
      distance: 14 + index * 1.2,
      vehicleId: key(1),
    };
    ledger.trips.push(trip);
    ledger.payments.push({
      id: key(30 + index),
      tripId: trip.id,
      kind: 'payout',
      amount: String(fares[index] + Number(trip.tip) - (index === 6 ? 120000 : 0)),
      date: trip.endedAt!,
    });
    ledger.transactions.push({
      id: key(50 + index),
      title: 'Đổ xăng · dữ liệu mẫu',
      kind: 'expense',
      amount: String(35000 + index * 5000),
      date: time,
      categoryId: key(2),
      vehicleId: key(1),
      maintenance: null,
    });
  }
  ledger.trips.push({
    ...ledger.trips[0],
    id: key(90),
    status: 'cancelled',
    start: 'Chuyến đã hủy · dữ liệu mẫu',
    startedAt: today.add({ hours: 8 }).toInstant().toString(),
    endedAt: null,
  });
  ledger.deadlines.push({
    id: key(100),
    vehicleId: key(1),
    title: 'Gia hạn bảo hiểm · dữ liệu mẫu',
    kind: 'insurance',
    dueDate: today.add({ days: 6 }).toPlainDate().toString(),
    completed: false,
  });
  return ledger;
}
