export type Money = string;
export type Platform = 'independent' | 'grab' | 'be' | 'xanhSM' | 'other';
export type TripStatus = 'completed' | 'inProgress' | 'pending' | 'cancelled';
export type Kind = 'income' | 'expense';
export type CommissionMode = 'separate' | 'withheld';
export interface Trip {
  id: string;
  start: string;
  destination: string;
  startedAt: string;
  endedAt: string | null;
  platform: Platform;
  status: TripStatus;
  fare: Money;
  tip: Money;
  commission: Money;
  additionalExpense: Money;
  distance: number | null;
  vehicleId: string | null;
}
export interface Transaction {
  id: string;
  title: string;
  kind: Kind;
  amount: Money;
  date: string;
  categoryId: string | null;
  vehicleId: string | null;
  maintenance: { odometer: string; notes: string } | null;
}
export interface Payment {
  id: string;
  tripId: string;
  kind: 'payout' | 'commission';
  amount: Money;
  date: string;
}
export interface Settlement {
  tripId: string;
  mode: CommissionMode;
}
export interface Category {
  id: string;
  name: string;
  kind: Kind;
}
export interface Vehicle {
  id: string;
  name: string;
  plate: string;
  odometer: string;
  archived: boolean;
}
export interface Deadline {
  id: string;
  vehicleId: string;
  title: string;
  kind: 'insurance' | 'inspection' | 'maintenance' | 'registration' | 'other';
  dueDate: string;
  completed: boolean;
}
export interface Ledger {
  schemaVersion: 1;
  trips: Trip[];
  transactions: Transaction[];
  payments: Payment[];
  settlements: Settlement[];
  categories: Category[];
  vehicles: Vehicle[];
  deadlines: Deadline[];
}
export interface StoredLedger {
  revision: string;
  ledger: Ledger;
}
export const emptyLedger = (): Ledger => ({
  schemaVersion: 1,
  trips: [],
  transactions: [],
  payments: [],
  settlements: [],
  categories: [],
  vehicles: [],
  deadlines: [],
});
export const platformNames: Record<Platform, string> = {
  independent: 'Tự do',
  grab: 'Grab',
  be: 'be',
  xanhSM: 'Xanh SM',
  other: 'Khác',
};
export const statusNames: Record<TripStatus, string> = {
  completed: 'Hoàn thành',
  inProgress: 'Đang chạy',
  pending: 'Chờ chạy',
  cancelled: 'Đã hủy',
};
export const deadlineNames = {
  insurance: 'Bảo hiểm',
  inspection: 'Đăng kiểm',
  maintenance: 'Bảo dưỡng',
  registration: 'Đăng ký xe',
  other: 'Khác',
};
export const accountingDate = (trip: Trip) => trip.endedAt ?? trip.startedAt;
export const id = () => crypto.randomUUID();
