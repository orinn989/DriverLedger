import { useRef, useState } from 'react';
import { MapPin, LocateFixed } from 'lucide-react';
import { FormDialog, Field, AmountField, errorText } from './common';
import { amount, inputAmount } from '../domain/money';
import { balance, saveTrip, saveTransaction, validate } from '../domain/ledger';
import {
  id,
  platformNames,
  statusNames,
  deadlineNames,
  type Trip,
  type Transaction,
  type Vehicle,
  type Category,
  type Deadline,
  type StoredLedger,
  type Ledger,
  type Payment,
  type Platform,
  type TripStatus,
  type Kind,
  type CommissionMode,
} from '../domain/models';
import { fromLocalDateTime, localDateTime, nowISO, day, instantMs } from '../domain/calendar';
type Props = {
  base: StoredLedger;
  save: (ledger: Ledger, revision: string) => Promise<void>;
  close: () => void;
};
function useDirty<T>(value: T) {
  const initial = useRef(JSON.stringify(value));
  return JSON.stringify(value) !== initial.current;
}
function RouteInput({
  label,
  value,
  change,
}: {
  label: string;
  value: string;
  change: (v: string) => void;
}) {
  const [hint, setHint] = useState('');
  const [locating, setLocating] = useState(false);
  return (
    <div className="field wide">
      <label>
        <span className="field-label">{label}</span>
        <input
          aria-label={label}
          value={value}
          onChange={(event) => change(event.target.value)}
          required
          maxLength={500}
          autoComplete="off"
        />
      </label>
      <div className="field-actions">
        <a
          className={`text-button ${!value.trim() ? 'disabled' : ''}`}
          href={value.trim() ? `https://maps.apple.com/?q=${encodeURIComponent(value)}` : undefined}
          target="_blank"
          rel="noreferrer"
        >
          <MapPin size={15} /> Xem bản đồ
        </a>
        <button
          type="button"
          className="text-button"
          disabled={locating}
          onClick={() => {
            if (!navigator.geolocation) {
              setHint('Trình duyệt chưa hỗ trợ vị trí. Bạn có thể nhập địa chỉ.');
              return;
            }
            setLocating(true);
            navigator.geolocation.getCurrentPosition(
              (position) => {
                change(
                  `${position.coords.latitude.toFixed(5)}, ${position.coords.longitude.toFixed(5)}`,
                );
                setLocating(false);
                setHint('Đã điền tọa độ. Bạn có thể sửa thành tên địa điểm trước khi lưu.');
              },
              () => {
                setLocating(false);
                setHint('Chưa lấy được vị trí. Kiểm tra quyền hoặc nhập địa chỉ bằng bàn phím.');
              },
              { timeout: 15000, maximumAge: 10000, enableHighAccuracy: false },
            );
          }}
        >
          <LocateFixed size={15} />
          {locating ? 'Đang định vị' : 'Điền vị trí'}
        </button>
      </div>
      {hint && (
        <span className="field-hint" role="status">
          {hint}
        </span>
      )}
    </div>
  );
}
export function TripEditor({
  base,
  record,
  vehicleId,
  save,
  close,
}: Props & { record?: Trip; vehicleId?: string }) {
  const [draft, set] = useState(() => ({
    start: record?.start ?? '',
    destination: record?.destination ?? '',
    startedAt: localDateTime(record?.startedAt ?? nowISO()),
    endedAt: localDateTime(record?.endedAt ?? record?.startedAt ?? nowISO()),
    status: record?.status ?? ('completed' as TripStatus),
    platform: record?.platform ?? ('independent' as Platform),
    fare: record?.fare ?? '0',
    tip: record?.tip ?? '0',
    commission: record?.commission ?? '0',
    additionalExpense: record?.additionalExpense ?? '0',
    distance: record?.distance?.toString().replace('.', ',') ?? '',
    vehicleId: record?.vehicleId ?? vehicleId ?? '',
  }));
  const dirty = useDirty(draft);
  const [recordId] = useState(record?.id ?? id());
  const change = <K extends keyof typeof draft>(key: K, value: (typeof draft)[K]) =>
    set((current) => ({ ...current, [key]: value }));
  return (
    <FormDialog
      title={record ? 'Sửa chuyến xe' : 'Ghi chuyến mới'}
      subtitle="Ghi hành trình, tiền chuyến và chi phí"
      dirty={dirty}
      onClose={close}
      onSave={async () => {
        const trip: Trip = {
          id: recordId,
          start: draft.start.trim(),
          destination: draft.destination.trim(),
          startedAt: fromLocalDateTime(draft.startedAt),
          endedAt: draft.status === 'completed' ? fromLocalDateTime(draft.endedAt) : null,
          status: draft.status,
          platform: draft.platform,
          fare: inputAmount(draft.fare),
          tip: inputAmount(draft.tip),
          commission: inputAmount(draft.commission),
          additionalExpense: inputAmount(draft.additionalExpense),
          distance: draft.distance.trim() === '' ? null : Number(draft.distance.replace(',', '.')),
          vehicleId: draft.vehicleId || null,
        };
        await save(saveTrip(base.ledger, trip), base.revision);
      }}
    >
      <div className="form-grid">
        <RouteInput label="Điểm đón" value={draft.start} change={(v) => change('start', v)} />
        <RouteInput
          label="Điểm đến"
          value={draft.destination}
          change={(v) => change('destination', v)}
        />
        <p className="note wide">
          Có thể dùng micro trên bàn phím điện thoại để đọc địa điểm. Ngày giờ theo Việt Nam.
        </p>
        <Field label="Khởi hành">
          <input
            aria-label="Khởi hành"
            type="datetime-local"
            value={draft.startedAt}
            onChange={(e) => change('startedAt', e.target.value)}
            required
          />
        </Field>
        {draft.status === 'completed' && (
          <Field label="Kết thúc">
            <input
              aria-label="Kết thúc"
              type="datetime-local"
              value={draft.endedAt}
              onChange={(e) => change('endedAt', e.target.value)}
              required
            />
          </Field>
        )}
        <Field label="Trạng thái">
          <select
            value={draft.status}
            onChange={(e) => change('status', e.target.value as TripStatus)}
          >
            {Object.entries(statusNames).map(([key, label]) => (
              <option key={key} value={key}>
                {label}
              </option>
            ))}
          </select>
        </Field>
        <Field label="Nền tảng">
          <select
            value={draft.platform}
            onChange={(e) => change('platform', e.target.value as Platform)}
          >
            {Object.entries(platformNames).map(([key, label]) => (
              <option key={key} value={key}>
                {label}
              </option>
            ))}
          </select>
        </Field>
        <Field label="Phương tiện">
          <select value={draft.vehicleId} onChange={(e) => change('vehicleId', e.target.value)}>
            <option value="">Chưa gán xe</option>
            {base.ledger.vehicles
              .filter((v) => !v.archived || v.id === draft.vehicleId)
              .map((v) => (
                <option key={v.id} value={v.id}>
                  {v.name}
                  {v.archived ? ' (đã lưu trữ)' : ''}
                </option>
              ))}
          </select>
        </Field>
        <Field label="Quãng đường (km)" hint="Tùy chọn, ví dụ 12,5">
          <input
            inputMode="decimal"
            value={draft.distance}
            onChange={(e) => change('distance', e.target.value)}
          />
        </Field>
        <h3 className="wide form-section">Số tiền · VND</h3>
        <AmountField label="Giá cước" value={draft.fare} onChange={(v) => change('fare', v)} />
        <AmountField label="Tiền boa" value={draft.tip} onChange={(v) => change('tip', v)} />
        <AmountField
          label="Hoa hồng"
          value={draft.commission}
          onChange={(v) => change('commission', v)}
        />
        <AmountField
          label="Chi phí đã trả"
          value={draft.additionalExpense}
          onChange={(v) => change('additionalExpense', v)}
        />
        <p className="note wide">
          Chỉ chuyến hoàn thành được tính vào lợi nhuận. Tiền nhận chuyến và hoa hồng trả riêng được
          ghi ở phần thanh toán sau khi lưu chuyến.
        </p>
      </div>
    </FormDialog>
  );
}
export function TransactionEditor({
  base,
  record,
  vehicleId,
  maintenance = false,
  save,
  close,
}: Props & { record?: Transaction; vehicleId?: string; maintenance?: boolean }) {
  const initialVehicle = record?.vehicleId ?? vehicleId ?? '';
  const [draft, set] = useState(() => ({
    title: record?.title ?? '',
    kind: record?.kind ?? ('expense' as Kind),
    amount: record?.amount ?? '0',
    date: localDateTime(record?.date ?? nowISO()),
    categoryId: record?.categoryId ?? '',
    vehicleId: initialVehicle,
    maintenance: Boolean(record?.maintenance || maintenance),
    odometer:
      record?.maintenance?.odometer ??
      base.ledger.vehicles.find((v) => v.id === initialVehicle)?.odometer ??
      '0',
    notes: record?.maintenance?.notes ?? '',
  }));
  const dirty = useDirty(draft);
  const [recordId] = useState(record?.id ?? id());
  const change = <K extends keyof typeof draft>(key: K, value: (typeof draft)[K]) =>
    set((current) => ({ ...current, [key]: value }));
  return (
    <FormDialog
      title={record ? 'Sửa thu chi' : draft.maintenance ? 'Ghi bảo dưỡng' : 'Ghi thu chi'}
      subtitle="Khoản thu chi độc lập đã phát sinh"
      dirty={dirty}
      onClose={close}
      onSave={async () => {
        const tx: Transaction = {
          id: recordId,
          title: draft.title.trim(),
          kind: draft.kind,
          amount: inputAmount(draft.amount),
          date: fromLocalDateTime(draft.date),
          categoryId: draft.categoryId || null,
          vehicleId: draft.vehicleId || null,
          maintenance: draft.maintenance
            ? { odometer: inputAmount(draft.odometer), notes: draft.notes.trim() }
            : null,
        };
        await save(saveTransaction(base.ledger, tx), base.revision);
      }}
      deleteAction={
        record
          ? async () => {
              await save(
                {
                  ...base.ledger,
                  transactions: base.ledger.transactions.filter((v) => v.id !== record.id),
                },
                base.revision,
              );
            }
          : undefined
      }
    >
      <div className="form-grid">
        <Field label="Nội dung" wide>
          <input
            value={draft.title}
            onChange={(e) => change('title', e.target.value)}
            required
            maxLength={250}
          />
        </Field>
        <Field label="Loại">
          <select
            value={draft.kind}
            onChange={(e) =>
              set((current) => ({
                ...current,
                kind: e.target.value as Kind,
                categoryId: '',
                maintenance: e.target.value === 'income' ? false : current.maintenance,
              }))
            }
          >
            <option value="expense">Khoản chi</option>
            <option value="income">Khoản thu</option>
          </select>
        </Field>
        <AmountField label="Số tiền" value={draft.amount} onChange={(v) => change('amount', v)} />
        <Field label="Ngày ghi nhận">
          <input
            type="datetime-local"
            value={draft.date}
            onChange={(e) => change('date', e.target.value)}
            required
          />
        </Field>
        <Field label="Danh mục">
          <select value={draft.categoryId} onChange={(e) => change('categoryId', e.target.value)}>
            <option value="">Chưa phân loại</option>
            {base.ledger.categories
              .filter((v) => v.kind === draft.kind)
              .map((v) => (
                <option value={v.id} key={v.id}>
                  {v.name}
                </option>
              ))}
          </select>
        </Field>
        <Field label="Phương tiện">
          <select
            value={draft.vehicleId}
            onChange={(e) => {
              const value = e.target.value;
              set((current) => ({
                ...current,
                vehicleId: value,
                odometer:
                  base.ledger.vehicles.find((v) => v.id === value)?.odometer ?? current.odometer,
              }));
            }}
          >
            <option value="">Chưa gán xe</option>
            {base.ledger.vehicles
              .filter((v) => !v.archived || v.id === draft.vehicleId)
              .map((v) => (
                <option value={v.id} key={v.id}>
                  {v.name}
                  {v.archived ? ' (đã lưu trữ)' : ''}
                </option>
              ))}
          </select>
        </Field>
        {draft.kind === 'expense' && (
          <label className="check-field wide">
            <input
              type="checkbox"
              checked={draft.maintenance}
              onChange={(e) => change('maintenance', e.target.checked)}
            />{' '}
            Đây là chi phí bảo dưỡng
          </label>
        )}
        {draft.maintenance && (
          <>
            <Field label="Đồng hồ km lúc bảo dưỡng">
              <input
                inputMode="numeric"
                value={draft.odometer}
                onChange={(e) => change('odometer', e.target.value)}
                required
              />
            </Field>
            <Field label="Ghi chú bảo dưỡng" wide>
              <textarea
                value={draft.notes}
                onChange={(e) => change('notes', e.target.value)}
                rows={3}
              />
            </Field>
          </>
        )}
        <p className="note wide">
          Không ghi lại tiền nhận chuyến hoặc hoa hồng tại đây. Chi phí bảo dưỡng chỉ tính một lần
          từ khoản chi này.
        </p>
      </div>
    </FormDialog>
  );
}
export function PaymentEditor({
  base,
  trip,
  mode,
  save,
  close,
}: Props & { trip: Trip; mode: CommissionMode }) {
  const due = balance(trip, base.ledger.payments, base.ledger.settlements);
  const [draft, set] = useState(() => ({
    kind:
      due.receivable === 0n && due.unpaidCommission > 0n
        ? ('commission' as const)
        : ('payout' as 'payout' | 'commission'),
    amount: (due.receivable === 0n ? due.unpaidCommission : due.receivable).toString(),
    date: localDateTime(
      instantMs(nowISO()) > instantMs(trip.endedAt ?? trip.startedAt)
        ? nowISO()
        : (trip.endedAt ?? trip.startedAt),
    ),
  }));
  const dirty = useDirty(draft);
  const [recordId] = useState(id());
  return (
    <FormDialog
      title="Ghi thanh toán chuyến"
      subtitle={`${trip.start} → ${trip.destination}`}
      dirty={dirty}
      onClose={close}
      onSave={async () => {
        const payment: Payment = {
          id: recordId,
          tripId: trip.id,
          kind: draft.kind,
          amount: inputAmount(draft.amount),
          date: fromLocalDateTime(draft.date),
        };
        if (amount(payment.amount) === 0n) throw new Error('Số tiền thanh toán phải lớn hơn 0.');
        const next = { ...base.ledger, payments: [...base.ledger.payments, payment] };
        validate(next);
        await save(next, base.revision);
      }}
    >
      <div className="form-grid">
        <Field label="Loại thanh toán" wide>
          <select
            value={draft.kind}
            onChange={(e) => {
              const kind = e.target.value as 'payout' | 'commission';
              set((v) => ({
                ...v,
                kind,
                amount: (kind === 'payout' ? due.receivable : due.unpaidCommission).toString(),
              }));
            }}
          >
            <option value="payout">Nhận tiền chuyến</option>
            {mode === 'separate' && <option value="commission">Trả hoa hồng riêng</option>}
          </select>
        </Field>
        <AmountField
          label="Số tiền thanh toán"
          value={draft.amount}
          onChange={(amount) => set((v) => ({ ...v, amount }))}
        />
        <Field label="Ngày thanh toán thực tế">
          <input
            type="datetime-local"
            value={draft.date}
            onChange={(e) => set((v) => ({ ...v, date: e.target.value }))}
            required
          />
        </Field>
        <p className="note wide">Có thể ghi từng phần. Không ghi trùng khoản này ở Thu chi.</p>
      </div>
    </FormDialog>
  );
}
export function VehicleEditor({ base, record, save, close }: Props & { record?: Vehicle }) {
  const [draft, set] = useState(() => ({
    name: record?.name ?? '',
    plate: record?.plate ?? '',
    odometer: record?.odometer ?? '0',
  }));
  const dirty = useDirty(draft);
  const [recordId] = useState(record?.id ?? id());
  return (
    <FormDialog
      title={record ? 'Sửa phương tiện' : 'Thêm phương tiện'}
      dirty={dirty}
      onClose={close}
      onSave={async () => {
        const vehicle: Vehicle = {
          id: recordId,
          name: draft.name.trim(),
          plate: draft.plate.trim().toUpperCase(),
          odometer: inputAmount(draft.odometer),
          archived: record?.archived ?? false,
        };
        const next = {
          ...base.ledger,
          vehicles: [...base.ledger.vehicles.filter((v) => v.id !== recordId), vehicle],
        };
        validate(next);
        await save(next, base.revision);
      }}
    >
      <div className="form-grid">
        <Field label="Tên xe" wide>
          <input
            value={draft.name}
            onChange={(e) => set((v) => ({ ...v, name: e.target.value }))}
            placeholder="Ví dụ: Toyota Vios"
            required
            maxLength={200}
          />
        </Field>
        <Field label="Biển số">
          <input
            value={draft.plate}
            onChange={(e) => set((v) => ({ ...v, plate: e.target.value }))}
            maxLength={30}
          />
        </Field>
        <Field label="Đồng hồ km hiện tại">
          <input
            inputMode="numeric"
            value={draft.odometer}
            onChange={(e) => set((v) => ({ ...v, odometer: e.target.value }))}
            required
          />
        </Field>
        <p className="note wide">
          Lưu trữ xe sẽ giữ toàn bộ lịch sử. Chỉ số km cần phù hợp với các lần bảo dưỡng đã ghi.
        </p>
      </div>
    </FormDialog>
  );
}
export function CategoryEditor({ base, record, save, close }: Props & { record?: Category }) {
  const [draft, set] = useState(() => ({
    name: record?.name ?? '',
    kind: record?.kind ?? ('expense' as Kind),
  }));
  const dirty = useDirty(draft);
  const [recordId] = useState(record?.id ?? id());
  return (
    <FormDialog
      title={record ? 'Sửa danh mục' : 'Thêm danh mục'}
      dirty={dirty}
      onClose={close}
      onSave={async () => {
        const next = {
          ...base.ledger,
          categories: [
            ...base.ledger.categories.filter((v) => v.id !== recordId),
            { id: recordId, name: draft.name.trim(), kind: draft.kind },
          ],
        };
        validate(next);
        await save(next, base.revision);
      }}
      deleteAction={
        record
          ? async () => {
              await save(
                {
                  ...base.ledger,
                  categories: base.ledger.categories.filter((v) => v.id !== record.id),
                  transactions: base.ledger.transactions.map((v) =>
                    v.categoryId === record.id ? { ...v, categoryId: null } : v,
                  ),
                },
                base.revision,
              );
            }
          : undefined
      }
    >
      <div className="form-grid">
        <Field label="Tên danh mục" wide>
          <input
            value={draft.name}
            onChange={(e) => set((v) => ({ ...v, name: e.target.value }))}
            required
            maxLength={100}
          />
        </Field>
        <Field label="Loại danh mục">
          <select
            value={draft.kind}
            onChange={(e) => set((v) => ({ ...v, kind: e.target.value as Kind }))}
          >
            <option value="expense">Khoản chi</option>
            <option value="income">Khoản thu</option>
          </select>
        </Field>
        <p className="note wide">Xóa danh mục chỉ bỏ phân loại, không xóa các khoản thu chi.</p>
      </div>
    </FormDialog>
  );
}
export function DeadlineEditor({
  base,
  record,
  vehicleId,
  save,
  close,
}: Props & { record?: Deadline; vehicleId: string }) {
  const [draft, set] = useState(() => ({
    title: record?.title ?? '',
    kind: record?.kind ?? ('insurance' as Deadline['kind']),
    dueDate: record?.dueDate ?? day(),
    completed: record?.completed ?? false,
  }));
  const dirty = useDirty(draft);
  const [recordId] = useState(record?.id ?? id());
  return (
    <FormDialog
      title={record ? 'Sửa hạn phương tiện' : 'Thêm hạn cần nhớ'}
      dirty={dirty}
      onClose={close}
      onSave={async () => {
        const next = {
          ...base.ledger,
          deadlines: [
            ...base.ledger.deadlines.filter((v) => v.id !== recordId),
            {
              id: recordId,
              vehicleId,
              title: draft.title.trim(),
              kind: draft.kind,
              dueDate: draft.dueDate,
              completed: draft.completed,
            },
          ],
        };
        validate(next);
        await save(next, base.revision);
      }}
      deleteAction={
        record
          ? async () => {
              await save(
                {
                  ...base.ledger,
                  deadlines: base.ledger.deadlines.filter((v) => v.id !== record.id),
                },
                base.revision,
              );
            }
          : undefined
      }
    >
      <div className="form-grid">
        <Field label="Tên hạn cần nhớ" wide>
          <input
            value={draft.title}
            onChange={(e) => set((v) => ({ ...v, title: e.target.value }))}
            required
            maxLength={200}
          />
        </Field>
        <Field label="Loại hạn">
          <select
            value={draft.kind}
            onChange={(e) => set((v) => ({ ...v, kind: e.target.value as Deadline['kind'] }))}
          >
            {Object.entries(deadlineNames).map(([key, label]) => (
              <option value={key} key={key}>
                {label}
              </option>
            ))}
          </select>
        </Field>
        <Field label="Đến ngày">
          <input
            type="date"
            value={draft.dueDate}
            onChange={(e) => set((v) => ({ ...v, dueDate: e.target.value }))}
            required
          />
        </Field>
        <label className="check-field wide">
          <input
            type="checkbox"
            checked={draft.completed}
            onChange={(e) => set((v) => ({ ...v, completed: e.target.checked }))}
          />{' '}
          Đã xử lý hạn này
        </label>
        <p className="note wide">
          Nhắc hạn xuất hiện trong ứng dụng khi bạn mở sổ. Bản web không hẹn thông báo khi đóng ứng
          dụng.
        </p>
      </div>
    </FormDialog>
  );
}
