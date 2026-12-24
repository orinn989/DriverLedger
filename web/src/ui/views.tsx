import { useMemo, useState } from 'react';
import {
  Plus,
  Search,
  Filter,
  CarFront,
  ArrowDownLeft,
  ArrowUpRight,
  CalendarClock,
  FileDown,
  TrendingUp,
  Wallet,
  Pencil,
  ChevronDown,
} from 'lucide-react';
import {
  type Ledger,
  type Trip,
  type Transaction,
  type Vehicle,
  accountingDate,
  platformNames,
  statusNames,
} from '../domain/models';
import { amount, add, vnd, number, MAX_VND } from '../domain/money';
import { report, chart } from '../domain/ledger';
import {
  day,
  displayDate,
  daysRemaining,
  instantMs,
  inInterval,
  intervalFor,
  periods,
  previousInterval,
  type Period,
  type Interval,
} from '../domain/calendar';
import { Empty, Badge, Money, SummaryCards, CashCards } from './common';
export const searchKey = (value: string) =>
  value
    .normalize('NFD')
    .replace(/\p{M}/gu, '')
    .replace(/đ/g, 'd')
    .replace(/Đ/g, 'D')
    .toLocaleLowerCase('vi');
export function TripRow({
  trip,
  ledger,
  onClick,
}: {
  trip: Trip;
  ledger: Ledger;
  onClick: () => void;
}) {
  const vehicle = ledger.vehicles.find((v) => v.id === trip.vehicleId);
  return (
    <button className="record-row" onClick={onClick}>
      <span className="record-icon blue">
        <CarFront size={21} />
      </span>
      <span className="record-body">
        <strong>
          {trip.start} <span className="route-arrow">→</span> {trip.destination}
        </strong>
        <span className="record-meta">
          {displayDate(trip.startedAt)} · {platformNames[trip.platform]}
          {vehicle ? ` · ${vehicle.name}` : ''}
        </span>
      </span>
      <span className="record-end">
        <strong>{vnd(trip.fare)}</strong>
        <Badge
          tone={
            trip.status === 'completed'
              ? 'green'
              : trip.status === 'cancelled'
                ? 'neutral'
                : 'orange'
          }
        >
          {statusNames[trip.status]}
        </Badge>
      </span>
    </button>
  );
}
export function TransactionRow({
  transaction: tx,
  ledger,
  onClick,
  readonly,
}: {
  transaction: Transaction;
  ledger: Ledger;
  onClick: () => void;
  readonly?: boolean;
}) {
  const category = ledger.categories.find((v) => v.id === tx.categoryId);
  return (
    <button className="record-row" onClick={onClick} disabled={readonly}>
      <span className={`record-icon ${tx.kind === 'income' ? 'green' : 'orange'}`}>
        {tx.kind === 'income' ? <ArrowDownLeft size={21} /> : <ArrowUpRight size={21} />}
      </span>
      <span className="record-body">
        <strong>{tx.title}</strong>
        <span className="record-meta">
          {displayDate(tx.date)} · {category?.name ?? 'Chưa phân loại'}
          {tx.maintenance ? ' · Bảo dưỡng' : ''}
        </span>
      </span>
      <span className={`record-end ${tx.kind === 'income' ? 'positive' : ''}`}>
        <strong>
          {tx.kind === 'income' ? '+' : '−'}
          {vnd(tx.amount)}
        </strong>
        <span className="small muted">{tx.kind === 'income' ? 'Khoản thu' : 'Khoản chi'}</span>
      </span>
    </button>
  );
}
export function ActivityChart({
  ledger,
  interval,
  title,
}: {
  ledger: Ledger;
  interval: Interval;
  title: string;
}) {
  const data = useMemo(() => chart(ledger, interval), [ledger, interval.start, interval.end]);
  const maximum = data.buckets.reduce(
    (max, value) => [max, value.revenue, value.costs].reduce((a, b) => (a > b ? a : b)),
    0n,
  );
  return (
    <section className="card">
      <div className="section-heading">
        <h2>{title}</h2>
        <span className="small muted">Theo {data.granularity}</span>
      </div>
      {maximum === 0n ? (
        <div className="chart-empty">
          <TrendingUp size={30} />
          <p>Chưa có phát sinh trong kỳ này</p>
        </div>
      ) : (
        <>
          <div
            className="chart-scroll"
            role="img"
            aria-label={`${title}. Biểu đồ doanh thu và chi phí theo ${data.granularity}; có bảng số liệu đầy đủ bên dưới.`}
          >
            <div className="bar-chart">
              {data.buckets.map((bucket, index) => (
                <div className="bar-column" key={bucket.date}>
                  <div
                    className="bar-pair"
                    title={`${displayDate(bucket.date, false)}: doanh thu ${vnd(bucket.revenue)}, chi phí ${vnd(bucket.costs)}`}
                  >
                    <span
                      className="bar revenue"
                      style={{ height: `${Number((bucket.revenue * 10000n) / maximum) / 100}%` }}
                    />
                    <span
                      className="bar cost"
                      style={{ height: `${Number((bucket.costs * 10000n) / maximum) / 100}%` }}
                    />
                  </div>
                  <span className="bar-label">
                    {data.buckets.length <= 12 || index % Math.ceil(data.buckets.length / 10) === 0
                      ? `${bucket.date.slice(8)}/${bucket.date.slice(5, 7)}`
                      : ''}
                  </span>
                </div>
              ))}
            </div>
          </div>
          <div className="chart-legend">
            <span>
              <i className="legend-dot revenue" /> Doanh thu
            </span>
            <span>
              <i className="legend-dot cost" /> Chi phí & hoa hồng
            </span>
          </div>
          <details className="chart-table">
            <summary>Xem bảng số liệu</summary>
            <div className="table-scroll">
              <table>
                <caption>Đơn vị VND · theo {data.granularity}</caption>
                <thead>
                  <tr>
                    <th scope="col">Ngày bắt đầu</th>
                    <th scope="col">Doanh thu</th>
                    <th scope="col">Chi phí</th>
                  </tr>
                </thead>
                <tbody>
                  {data.buckets.map((value) => (
                    <tr key={value.date}>
                      <th scope="row">{displayDate(value.date, false)}</th>
                      <td>{vnd(value.revenue)}</td>
                      <td>{vnd(value.costs)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </details>
        </>
      )}
    </section>
  );
}
interface DashboardProps {
  ledger: Ledger;
  asOf: string;
  readonly: boolean;
  addTrip: () => void;
  addTransaction: () => void;
  openTrip: (v: Trip) => void;
  openTransaction: (v: Transaction) => void;
  openVehicle: (v: Vehicle) => void;
  navigate: (tab: string) => void;
  enableDemo: () => void;
}
export function Dashboard({
  ledger,
  asOf,
  readonly,
  addTrip,
  addTransaction,
  openTrip,
  openTransaction,
  openVehicle,
  navigate,
  enableDemo,
}: DashboardProps) {
  const [period, setPeriod] = useState<Period>('today');
  const interval = useMemo(() => intervalFor(period, asOf), [period, asOf]);
  const summary = useMemo(() => report(ledger, interval), [ledger, interval]);
  const recentTrips = useMemo(
    () =>
      [...ledger.trips].sort((a, b) => instantMs(b.startedAt) - instantMs(a.startedAt)).slice(0, 3),
    [ledger],
  );
  const deadlines = ledger.deadlines
    .filter(
      (v) =>
        !v.completed &&
        !ledger.vehicles.find((vehicle) => vehicle.id === v.vehicleId)?.archived &&
        daysRemaining(v.dueDate, asOf) <= 30,
    )
    .sort((a, b) => a.dueDate.localeCompare(b.dueDate));
  return (
    <>
      <div className="page-heading">
        <div>
          <p className="eyebrow">SỔ TÀI XẾ CỦA BẠN</p>
          <h1>Tổng quan</h1>
          <p className="muted">
            {new Intl.DateTimeFormat('vi-VN', {
              weekday: 'long',
              day: 'numeric',
              month: 'long',
              timeZone: 'Asia/Ho_Chi_Minh',
            }).format(new Date(asOf))}
          </p>
        </div>
        <div className="segmented" aria-label="Kỳ tổng quan">
          {(['today', '7days', 'month'] as Period[]).map((key) => (
            <button
              key={key}
              aria-pressed={period === key}
              className={period === key ? 'selected' : ''}
              onClick={() => setPeriod(key)}
            >
              {periods[key]}
            </button>
          ))}
        </div>
      </div>
      <section className="profit-card">
        <div>
          <p className="hero-label">Lợi nhuận vận hành · {periods[period].toLowerCase()}</p>
          <strong className="hero-amount" data-testid="dashboard-profit">
            {vnd(summary.profit)}
          </strong>
          <p className="hero-note">
            Doanh thu {vnd(summary.revenue)} · Chi phí {vnd(summary.costs)}
          </p>
        </div>
        <div className="hero-actions">
          <button className="button light" onClick={addTrip} disabled={readonly}>
            <Plus size={19} /> Ghi chuyến mới
          </button>
          <button className="button hero-secondary" onClick={addTransaction} disabled={readonly}>
            Ghi thu chi
          </button>
        </div>
      </section>
      <SummaryCards summary={summary} />
      {!ledger.trips.length && !ledger.transactions.length ? (
        <section className="card">
          <Empty
            title="Chuyến đầu tiên, sổ đầu tiên"
            description="Ghi chuyến xe và các khoản chi để biết mình thực nhận bao nhiêu sau mỗi ngày chạy."
            action={
              <>
                <button className="button primary" onClick={addTrip} disabled={readonly}>
                  <Plus size={18} /> Ghi chuyến đầu tiên
                </button>
                <button className="button ghost" onClick={enableDemo}>
                  Xem dữ liệu mẫu
                </button>
              </>
            }
          />
        </section>
      ) : null}
      <div className="dashboard-columns">
        <ActivityChart
          ledger={ledger}
          interval={intervalFor('7days', asOf)}
          title="Nhịp chạy 7 ngày qua"
        />
        <section className="card">
          <div className="section-heading">
            <h2>
              <CalendarClock size={20} /> Hạn cần nhớ
            </h2>
            <Badge>Trong ứng dụng</Badge>
          </div>
          {deadlines.length ? (
            <div className="deadline-list">
              {deadlines.slice(0, 4).map((value) => {
                const days = daysRemaining(value.dueDate, asOf);
                const vehicle = ledger.vehicles.find((v) => v.id === value.vehicleId)!;
                return (
                  <button
                    className="deadline-row"
                    key={value.id}
                    onClick={() => openVehicle(vehicle)}
                  >
                    <span className={`deadline-day ${days < 0 ? 'overdue' : ''}`}>
                      {days < 0 ? 'Quá' : days}
                      <small>{days < 0 ? 'hạn' : 'ngày'}</small>
                    </span>
                    <span>
                      <strong>{value.title}</strong>
                      <small>
                        {vehicle.name} · {displayDate(value.dueDate, false)}
                      </small>
                    </span>
                  </button>
                );
              })}
            </div>
          ) : (
            <p className="quiet-empty">
              Chưa có hạn xe trong 30 ngày tới. Thêm bảo hiểm, đăng kiểm hoặc bảo dưỡng tại Phương
              tiện.
            </p>
          )}
          <button className="text-button" onClick={() => navigate('settings')}>
            Quản lý phương tiện
          </button>
        </section>
      </div>
      <CashCards summary={summary} />
      <section className="card">
        <div className="section-heading">
          <h2>Chuyến xe gần đây</h2>
          <button className="text-button" onClick={() => navigate('trips')}>
            Xem tất cả
          </button>
        </div>
        {recentTrips.length ? (
          recentTrips.map((trip) => (
            <TripRow key={trip.id} trip={trip} ledger={ledger} onClick={() => openTrip(trip)} />
          ))
        ) : (
          <p className="quiet-empty">Chưa có chuyến xe được ghi.</p>
        )}
      </section>
      {ledger.transactions.length ? (
        <section className="card">
          <div className="section-heading">
            <h2>Thu chi gần đây</h2>
            <button className="text-button" onClick={() => navigate('transactions')}>
              Xem tất cả
            </button>
          </div>
          {[...ledger.transactions]
            .sort((a, b) => instantMs(b.date) - instantMs(a.date))
            .slice(0, 3)
            .map((tx) => (
              <TransactionRow
                transaction={tx}
                ledger={ledger}
                key={tx.id}
                onClick={() => openTransaction(tx)}
                readonly={readonly}
              />
            ))}
        </section>
      ) : null}
      <p className="footnote">
        Lợi nhuận chưa bao gồm khấu hao xe và chi phí định kỳ chưa cấu hình.
      </p>
    </>
  );
}
export function Trips({
  ledger,
  readonly,
  addTrip,
  openTrip,
}: {
  ledger: Ledger;
  readonly: boolean;
  addTrip: () => void;
  openTrip: (trip: Trip) => void;
}) {
  const [search, setSearch] = useState('');
  const [status, setStatus] = useState('');
  const [platform, setPlatform] = useState('');
  const [sort, setSort] = useState('newest');
  const [limit, setLimit] = useState(40);
  const filtered = useMemo(
    () =>
      ledger.trips
        .filter(
          (value) =>
            (!status || value.status === status) &&
            (!platform || value.platform === platform) &&
            searchKey(`${value.start} ${value.destination}`).includes(searchKey(search)),
        )
        .sort((a, b) => {
          const difference = sort === 'fare' ? amount(a.fare) - amount(b.fare) : 0n;
          return sort === 'fare'
            ? difference > 0n
              ? -1
              : difference < 0n
                ? 1
                : a.id.localeCompare(b.id)
            : (instantMs(a.startedAt) - instantMs(b.startedAt)) * (sort === 'oldest' ? 1 : -1) ||
                a.id.localeCompare(b.id);
        }),
    [ledger.trips, search, status, platform, sort],
  );
  const reset = (fn: () => void) => {
    fn();
    setLimit(40);
  };
  return (
    <>
      <div className="page-heading">
        <div>
          <p className="eyebrow">HÀNH TRÌNH</p>
          <h1>Chuyến xe</h1>
          <p className="muted">{number(ledger.trips.length)} chuyến đã ghi trong sổ</p>
        </div>
        <button className="button primary" disabled={readonly} onClick={addTrip}>
          <Plus size={19} /> Thêm chuyến
        </button>
      </div>
      <section className="card filters">
        <label className="search-field">
          <Search size={19} />
          <input
            aria-label="Tìm chuyến xe"
            placeholder="Tìm điểm đón hoặc điểm đến"
            value={search}
            onChange={(e) => reset(() => setSearch(e.target.value))}
          />
        </label>
        <div className="filter-selects">
          <label>
            <span className="sr-only">Lọc trạng thái</span>
            <select value={status} onChange={(e) => reset(() => setStatus(e.target.value))}>
              <option value="">Tất cả trạng thái</option>
              {Object.entries(statusNames).map(([key, name]) => (
                <option key={key} value={key}>
                  {name}
                </option>
              ))}
            </select>
          </label>
          <label>
            <span className="sr-only">Lọc nền tảng</span>
            <select value={platform} onChange={(e) => reset(() => setPlatform(e.target.value))}>
              <option value="">Tất cả nền tảng</option>
              {Object.entries(platformNames).map(([key, name]) => (
                <option key={key} value={key}>
                  {name}
                </option>
              ))}
            </select>
          </label>
          <label>
            <span className="sr-only">Sắp xếp chuyến</span>
            <select value={sort} onChange={(e) => reset(() => setSort(e.target.value))}>
              <option value="newest">Mới nhất</option>
              <option value="oldest">Cũ nhất</option>
              <option value="fare">Giá cước cao nhất</option>
            </select>
          </label>
        </div>
      </section>
      <section className="card record-list">
        <div className="section-heading">
          <h2>Lịch sử chuyến</h2>
          <span className="small muted">{number(filtered.length)} kết quả</span>
        </div>
        {filtered.length ? (
          filtered
            .slice(0, limit)
            .map((trip) => (
              <TripRow key={trip.id} trip={trip} ledger={ledger} onClick={() => openTrip(trip)} />
            ))
        ) : (
          <Empty
            title={ledger.trips.length ? 'Không tìm thấy chuyến' : 'Chưa có chuyến xe'}
            description={
              ledger.trips.length
                ? 'Thử nội dung tìm kiếm hoặc bộ lọc khác.'
                : 'Ghi chuyến đầu tiên để bắt đầu theo dõi lợi nhuận.'
            }
          />
        )}{' '}
        {filtered.length > limit && (
          <button className="button ghost load-more" onClick={() => setLimit((v) => v + 40)}>
            Xem thêm 40 chuyến <ChevronDown size={17} />
          </button>
        )}
      </section>
    </>
  );
}
export function Transactions({
  ledger,
  readonly,
  addTransaction,
  openTransaction,
}: {
  ledger: Ledger;
  readonly: boolean;
  addTransaction: () => void;
  openTransaction: (tx: Transaction) => void;
}) {
  const [search, setSearch] = useState('');
  const [kind, setKind] = useState('');
  const [category, setCategory] = useState('');
  const [sort, setSort] = useState('newest');
  const [limit, setLimit] = useState(40);
  const records = useMemo(
    () =>
      ledger.transactions
        .filter(
          (v) =>
            (!kind || kind === v.kind) &&
            (!category || category === v.categoryId) &&
            searchKey(v.title).includes(searchKey(search)),
        )
        .sort((a, b) =>
          sort === 'amount'
            ? amount(a.amount) > amount(b.amount)
              ? -1
              : amount(a.amount) < amount(b.amount)
                ? 1
                : a.id.localeCompare(b.id)
            : instantMs(b.date) - instantMs(a.date) || a.id.localeCompare(b.id),
        ),
    [ledger.transactions, search, kind, category, sort],
  );
  return (
    <>
      <div className="page-heading">
        <div>
          <p className="eyebrow">KHOẢN THU CHI ĐỘC LẬP</p>
          <h1>Thu chi</h1>
          <p className="muted">Ghi chi phí, thu nhập ngoài tiền thanh toán chuyến</p>
        </div>
        <button className="button primary" onClick={addTransaction} disabled={readonly}>
          <Plus size={19} /> Thêm thu chi
        </button>
      </div>
      <section className="card filters">
        <label className="search-field">
          <Search size={19} />
          <input
            aria-label="Tìm thu chi"
            placeholder="Tìm nội dung thu chi"
            value={search}
            onChange={(e) => {
              setSearch(e.target.value);
              setLimit(40);
            }}
          />
        </label>
        <div className="filter-selects">
          <label>
            <span className="sr-only">Lọc loại thu chi</span>
            <select
              value={kind}
              onChange={(e) => {
                setKind(e.target.value);
                setLimit(40);
              }}
            >
              <option value="">Tất cả thu chi</option>
              <option value="income">Khoản thu</option>
              <option value="expense">Khoản chi</option>
            </select>
          </label>
          <label>
            <span className="sr-only">Lọc danh mục</span>
            <select
              value={category}
              onChange={(e) => {
                setCategory(e.target.value);
                setLimit(40);
              }}
            >
              <option value="">Tất cả danh mục</option>
              {ledger.categories.map((v) => (
                <option value={v.id} key={v.id}>
                  {v.name}
                </option>
              ))}
            </select>
          </label>
          <label>
            <span className="sr-only">Sắp xếp thu chi</span>
            <select
              value={sort}
              onChange={(e) => {
                setSort(e.target.value);
                setLimit(40);
              }}
            >
              <option value="newest">Mới nhất</option>
              <option value="amount">Số tiền cao nhất</option>
            </select>
          </label>
        </div>
      </section>
      <section className="card record-list">
        <div className="section-heading">
          <h2>Các khoản đã ghi</h2>
          <span className="small muted">{number(records.length)} kết quả</span>
        </div>
        {records.length ? (
          records
            .slice(0, limit)
            .map((tx) => (
              <TransactionRow
                key={tx.id}
                transaction={tx}
                ledger={ledger}
                readonly={readonly}
                onClick={() => openTransaction(tx)}
              />
            ))
        ) : (
          <Empty
            title="Chưa có thu chi phù hợp"
            description="Ghi một khoản thu hoặc chi độc lập, hoặc thử bộ lọc khác."
          />
        )}
        {records.length > limit && (
          <button className="button ghost load-more" onClick={() => setLimit((v) => v + 40)}>
            Xem thêm 40 khoản
          </button>
        )}
      </section>
      <p className="footnote">
        Tiền nhận chuyến và hoa hồng trả riêng được ghi tại chi tiết chuyến, tránh tính trùng.
      </p>
    </>
  );
}
export function Reports({
  ledger,
  asOf,
  exportReport,
}: {
  ledger: Ledger;
  asOf: string;
  exportReport: (interval: Interval, data?: Ledger) => void;
}) {
  const [period, setPeriod] = useState<Period>('month');
  const [start, setStart] = useState(day(intervalFor('month', asOf).start));
  const [end, setEnd] = useState(day(asOf));
  const [vehicleId, setVehicle] = useState('');
  const selected = useMemo(() => {
    try {
      const interval = intervalFor(period, asOf, start, end);
      return {
        interval,
        summary: report(ledger, interval, vehicleId || undefined),
        previous: report(ledger, previousInterval(period, interval), vehicleId || undefined),
      };
    } catch (error) {
      return { error: error instanceof Error ? error.message : 'Khoảng ngày chưa hợp lệ.' };
    }
  }, [ledger, period, asOf, start, end, vehicleId]);
  const filteredLedger = useMemo(() => {
    if (!vehicleId) return ledger;
    const trips = ledger.trips.filter((v) => v.vehicleId === vehicleId);
    const ids = new Set(trips.map((v) => v.id));
    return {
      ...ledger,
      trips,
      transactions: ledger.transactions.filter((v) => v.vehicleId === vehicleId),
      payments: ledger.payments.filter((v) => ids.has(v.tripId)),
      settlements: ledger.settlements.filter((v) => ids.has(v.tripId)),
    };
  }, [ledger, vehicleId]);
  const analytics = useMemo(() => {
    if (!selected.interval) return null;
    const platform = new Map<string, bigint>(),
      categories = new Map<string, { key: string; name: string; kind: string; total: bigint }>();
    for (const trip of filteredLedger.trips)
      if (trip.status === 'completed' && inInterval(accountingDate(trip), selected.interval))
        platform.set(
          trip.platform,
          add(platform.get(trip.platform) ?? 0n, amount(trip.fare), amount(trip.tip)),
        );
    for (const tx of filteredLedger.transactions)
      if (inInterval(tx.date, selected.interval)) {
        const key = `${tx.kind}/${tx.categoryId ?? 'none'}`;
        const value = categories.get(key) ?? {
          key,
          name: ledger.categories.find((v) => v.id === tx.categoryId)?.name ?? 'Chưa phân loại',
          kind: tx.kind,
          total: 0n,
        };
        value.total = add(value.total, amount(tx.amount));
        categories.set(key, value);
      }
    return { platforms: [...platform], categories: [...categories.values()] };
  }, [filteredLedger, selected.interval, ledger.categories]);
  return (
    <>
      <div className="page-heading">
        <div>
          <p className="eyebrow">HIỂU RÕ TỪNG ĐỒNG</p>
          <h1>Báo cáo</h1>
          <p className="muted">Lợi nhuận, dòng tiền và các khoản còn phải thu</p>
        </div>
        <button
          className="button secondary"
          disabled={!selected.interval}
          onClick={() => selected.interval && exportReport(selected.interval, filteredLedger)}
        >
          <FileDown size={19} /> Xuất CSV
        </button>
      </div>
      <section className="card filters">
        <div className="filter-selects">
          <label className="field">
            <span className="field-label">Kỳ báo cáo</span>
            <select value={period} onChange={(e) => setPeriod(e.target.value as Period)}>
              {Object.entries(periods).map(([key, name]) => (
                <option key={key} value={key}>
                  {name}
                </option>
              ))}
            </select>
          </label>
          <label className="field">
            <span className="field-label">Phương tiện</span>
            <select value={vehicleId} onChange={(e) => setVehicle(e.target.value)}>
              <option value="">Tất cả phương tiện</option>
              {ledger.vehicles.map((v) => (
                <option value={v.id} key={v.id}>
                  {v.name}
                  {v.archived ? ' (đã lưu trữ)' : ''}
                </option>
              ))}
            </select>
          </label>
          {period === 'custom' && (
            <>
              <label className="field">
                <span className="field-label">Từ ngày</span>
                <input type="date" value={start} onChange={(e) => setStart(e.target.value)} />
              </label>
              <label className="field">
                <span className="field-label">Đến hết ngày</span>
                <input type="date" value={end} onChange={(e) => setEnd(e.target.value)} />
              </label>
            </>
          )}
        </div>
      </section>
      {selected.error ? (
        <div className="error-box" role="alert">
          {selected.error}
        </div>
      ) : selected.summary && selected.interval ? (
        <>
          <section className="profit-card report-profit">
            <div>
              <p className="hero-label">Lợi nhuận vận hành · {periods[period]}</p>
              <strong className="hero-amount" data-testid="report-profit">
                {vnd(selected.summary.profit)}
              </strong>
              <p className="hero-note">
                {displayDate(selected.interval.start, false)} ·{' '}
                {displayDate(new Date(instantMs(selected.interval.end) - 1).toISOString(), false)}
              </p>
            </div>
            <div className="comparison">
              <span>Kỳ trước {vnd(selected.previous!.profit)}</span>
              {(() => {
                const delta = selected.summary!.profit - selected.previous!.profit;
                return (
                  <strong>
                    {delta >= -MAX_VND && delta <= MAX_VND
                      ? `${delta > 0n ? '+' : ''}${vnd(delta)}`
                      : 'Vượt giới hạn so sánh'}
                  </strong>
                );
              })()}
              <small>So với toàn bộ kỳ liền trước</small>
            </div>
          </section>
          <SummaryCards summary={selected.summary} />
          <ActivityChart
            ledger={filteredLedger}
            interval={selected.interval}
            title="Doanh thu & chi phí"
          />
          <CashCards summary={selected.summary} />
          <div className="dashboard-columns">
            <section className="card">
              <div className="section-heading">
                <h2>Doanh thu theo nền tảng</h2>
              </div>
              {analytics?.platforms.length ? (
                analytics.platforms.map(([platform, value]) => (
                  <div className="value-row" key={platform}>
                    <span>{platformNames[platform as keyof typeof platformNames]}</span>
                    <Money value={value} />
                  </div>
                ))
              ) : (
                <p className="quiet-empty">Chưa có chuyến hoàn thành trong kỳ.</p>
              )}
              <p className="note">Gồm giá cước và boa của chuyến hoàn thành.</p>
            </section>
            <section className="card">
              <div className="section-heading">
                <h2>Thu chi theo danh mục</h2>
              </div>
              {analytics?.categories.length ? (
                analytics.categories.map((value) => (
                  <div className="value-row" key={value.key}>
                    <span>
                      {value.name}
                      <small>{value.kind === 'income' ? 'Khoản thu' : 'Khoản chi'}</small>
                    </span>
                    <Money value={value.total} />
                  </div>
                ))
              ) : (
                <p className="quiet-empty">Chưa có khoản thu chi trong kỳ.</p>
              )}
            </section>
          </div>
          <p className="footnote">
            Tính theo giờ Việt Nam, gồm trọn ngày kết thúc. Chưa tính khấu hao xe và chi phí định kỳ
            chưa cấu hình.
          </p>
        </>
      ) : null}
    </>
  );
}
