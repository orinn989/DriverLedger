import { validate, report } from './ledger';
import { accountingDate, type Ledger } from './models';
import { inInterval, displayDate, nowISO, type Interval } from './calendar';
import { vnd } from './money';
export const MAX_BACKUP_BYTES = 50 * 1024 * 1024;
export function encodeBackup(ledger: Ledger): string {
  validate(ledger);
  const text = JSON.stringify(
    { format: 'driverledger-web', version: 1, createdAt: nowISO(), ledger },
    null,
    2,
  );
  if (new TextEncoder().encode(text).length > MAX_BACKUP_BYTES)
    throw new Error('Bản sao vượt giới hạn 50 MB.');
  return text;
}
export function decodeBackup(text: string): Ledger {
  if (new TextEncoder().encode(text).length > MAX_BACKUP_BYTES)
    throw new Error('File vượt giới hạn 50 MB.');
  try {
    const value = JSON.parse(text);
    if (value.format !== 'driverledger-web' || value.version !== 1) throw new Error();
    validate(value.ledger);
    return value.ledger;
  } catch {
    throw new Error(
      'Không thể đọc bản sao: file không đúng định dạng DriveLedger web, phiên bản chưa hỗ trợ hoặc dữ liệu không nhất quán. Sổ hiện tại được giữ nguyên.',
    );
  }
}
export function mergeBackup(current: Ledger, incoming: Ledger): Ledger {
  const merge = <T>(left: T[], right: T[], key: (v: T) => string): T[] => [
    ...new Map([...left, ...right].map((v) => [key(v), v])).values(),
  ];
  const next: Ledger = {
    schemaVersion: 1,
    trips: merge(current.trips, incoming.trips, (v) => v.id),
    transactions: merge(current.transactions, incoming.transactions, (v) => v.id),
    payments: merge(current.payments, incoming.payments, (v) => v.id),
    settlements: merge(current.settlements, incoming.settlements, (v) => v.tripId),
    categories: merge(current.categories, incoming.categories, (v) => v.id),
    vehicles: merge(current.vehicles, incoming.vehicles, (v) => v.id),
    deadlines: merge(current.deadlines, incoming.deadlines, (v) => v.id),
  };
  validate(next);
  return next;
}
const quote = (text: string) => `"${text.replaceAll('"', '""')}"`;
const safe = (text: string) =>
  /^[\t\r\n]/.test(text) || /^[=+@-]/.test(text.trimStart()) ? `'${text}` : text;
export function exportCSV(ledger: Ledger, interval: Interval): string {
  validate(ledger);
  report(ledger, interval);
  const rows: string[][] = [
    [
      'Loại bản ghi',
      'Ngày (Việt Nam)',
      'Nội dung',
      'Trạng thái / Loại',
      'Giá cước / Số tiền VND',
      'Boa VND',
      'Hoa hồng VND',
      'Chi phí chuyến VND',
    ],
  ];
  for (const trip of ledger.trips)
    if (trip.status === 'completed' && inInterval(accountingDate(trip), interval))
      rows.push([
        'Chuyến xe',
        displayDate(accountingDate(trip)),
        safe(`${trip.start} → ${trip.destination}`),
        'Hoàn thành',
        vnd(trip.fare),
        vnd(trip.tip),
        vnd(trip.commission),
        vnd(trip.additionalExpense),
      ]);
  for (const tx of ledger.transactions)
    if (inInterval(tx.date, interval))
      rows.push([
        'Thu chi độc lập',
        displayDate(tx.date),
        safe(tx.title),
        tx.kind === 'income' ? 'Thu' : 'Chi',
        vnd(tx.amount),
        '',
        '',
        '',
      ]);
  const trips = new Map(ledger.trips.map((v) => [v.id, v]));
  for (const payment of ledger.payments)
    if (inInterval(payment.date, interval)) {
      const trip = trips.get(payment.tripId)!;
      rows.push([
        'Thanh toán chuyến',
        displayDate(payment.date),
        safe(`${trip.start} → ${trip.destination}`),
        payment.kind === 'payout' ? 'Nhận tiền chuyến' : 'Trả hoa hồng',
        vnd(payment.amount),
        '',
        '',
        '',
      ]);
    }
  return '\uFEFF' + rows.map((row) => row.map(quote).join(',')).join('\r\n') + '\r\n';
}
