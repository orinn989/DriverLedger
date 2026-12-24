import { useEffect, useRef, useState, type FormEvent, type ReactNode } from 'react';
import {
  X,
  LoaderCircle,
  ArrowDownLeft,
  ArrowUpRight,
  CarFront,
  Wallet,
  Route,
  Inbox,
} from 'lucide-react';
import { number, vnd } from '../domain/money';
import type { Summary } from '../domain/ledger';
export const errorText = (error: unknown) =>
  error instanceof TypeError || error instanceof RangeError
    ? 'Thông tin chưa hợp lệ. Vui lòng kiểm tra các trường và thử lại.'
    : error instanceof Error
      ? error.message
      : 'Chưa thể hoàn tất. Dữ liệu cũ được giữ nguyên.';
export function Modal({
  title,
  subtitle,
  onClose,
  children,
  busy = false,
}: {
  title: string;
  subtitle?: string;
  onClose: () => void;
  children: ReactNode;
  busy?: boolean;
}) {
  const ref = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    const opener = document.activeElement as HTMLElement | null;
    const node = ref.current!;
    if (!node.open) node.showModal();
    return () => {
      node.close();
      if (opener?.isConnected) opener.focus();
    };
  }, []);
  return (
    <dialog
      ref={ref}
      aria-labelledby="dialog-title"
      className="modal"
      onCancel={(event) => {
        event.preventDefault();
        if (!busy) onClose();
      }}
    >
      <header className="modal-header">
        <div>
          <h2 id="dialog-title">{title}</h2>
          {subtitle && <p className="muted">{subtitle}</p>}
        </div>
        <button
          className="icon-button"
          type="button"
          aria-label="Đóng biểu mẫu"
          onClick={onClose}
          disabled={busy}
        >
          <X size={22} />
        </button>
      </header>
      {children}
    </dialog>
  );
}
export function FormDialog({
  title,
  subtitle,
  children,
  onClose,
  dirty,
  onSave,
  deleteAction,
  saveLabel = 'Lưu',
}: {
  title: string;
  subtitle?: string;
  children: ReactNode;
  onClose: () => void;
  dirty: boolean;
  onSave: () => Promise<void>;
  deleteAction?: () => Promise<void>;
  saveLabel?: string;
}) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const close = () => {
    if (!busy && (!dirty || confirm('Bỏ các thay đổi chưa lưu?'))) onClose();
  };
  const save = async (event: FormEvent) => {
    event.preventDefault();
    if (busy) return;
    setBusy(true);
    setError('');
    try {
      await onSave();
    } catch (error) {
      setError(errorText(error));
    } finally {
      setBusy(false);
    }
  };
  return (
    <Modal title={title} subtitle={subtitle} onClose={close} busy={busy}>
      <form onSubmit={save}>
        <div className="modal-body">
          <fieldset disabled={busy} className="fields-reset">
            {children}
          </fieldset>
          {error && (
            <p className="error-box" role="alert">
              {error}
            </p>
          )}
        </div>
        <footer className="modal-footer">
          {deleteAction && (
            <button
              type="button"
              className="button danger ghost"
              disabled={busy}
              onClick={async () => {
                if (!confirm('Xóa bản ghi này? Thao tác này sẽ cập nhật sổ và báo cáo.')) return;
                setBusy(true);
                try {
                  await deleteAction();
                } catch (error) {
                  setError(errorText(error));
                } finally {
                  setBusy(false);
                }
              }}
            >
              Xóa
            </button>
          )}
          <span className="spacer" />
          <button type="button" className="button ghost" onClick={close} disabled={busy}>
            Hủy
          </button>
          <button className="button primary" type="submit" disabled={busy}>
            {busy ? <LoaderCircle className="spin" size={18} /> : null}
            {busy ? 'Đang lưu' : saveLabel}
          </button>
        </footer>
      </form>
    </Modal>
  );
}
export function Field({
  label,
  children,
  hint,
  wide = false,
}: {
  label: string;
  children: ReactNode;
  hint?: string;
  wide?: boolean;
}) {
  return (
    <label className={`field ${wide ? 'wide' : ''}`}>
      <span className="field-label">{label}</span>
      {children}
      {hint && <span className="field-hint">{hint}</span>}
    </label>
  );
}
export function AmountField({
  label,
  value,
  onChange,
}: {
  label: string;
  value: string;
  onChange: (v: string) => void;
}) {
  return (
    <Field label={label}>
      <span className="amount-input">
        <input
          aria-label={label}
          inputMode="numeric"
          value={value}
          onChange={(event) => onChange(event.target.value)}
          onFocus={(event) => event.currentTarget.select()}
          required
        />
        <span>đ</span>
      </span>
    </Field>
  );
}
export function Empty({
  title,
  description,
  action,
}: {
  title: string;
  description: string;
  action?: ReactNode;
}) {
  return (
    <div className="empty">
      <span className="empty-icon">
        <Inbox size={32} />
      </span>
      <h3>{title}</h3>
      <p className="muted">{description}</p>
      {action && <div className="button-row">{action}</div>}
    </div>
  );
}
export function Badge({ children, tone = '' }: { children: ReactNode; tone?: string }) {
  return <span className={`badge ${tone}`}>{children}</span>;
}
export function Money({ value, signed = false }: { value: string | bigint; signed?: boolean }) {
  const negative = typeof value === 'bigint' && value < 0n;
  return (
    <span className={`money ${signed ? (negative ? 'negative' : 'positive') : ''}`}>
      {vnd(value)}
    </span>
  );
}
export function SummaryCards({ summary }: { summary: Summary }) {
  const cards = [
    {
      label: 'Doanh thu gộp',
      value: vnd(summary.revenue),
      Icon: ArrowDownLeft,
      tone: 'green',
      note: 'Giá cước, boa và thu độc lập',
    },
    {
      label: 'Tổng chi phí',
      value: vnd(summary.costs),
      Icon: ArrowUpRight,
      tone: 'orange',
      note: 'Chi phí vận hành và hoa hồng',
    },
    {
      label: 'Chuyến hoàn thành',
      value: number(summary.trips),
      Icon: CarFront,
      tone: 'blue',
      note: summary.trips
        ? `Bình quân ${vnd(summary.tripRevenue / BigInt(summary.trips))} / chuyến`
        : 'Chỉ tính chuyến đã hoàn thành',
    },
    {
      label: 'Quãng đường',
      value: summary.hasDistance ? `${number(summary.distance)} km` : 'Chưa ghi',
      Icon: Route,
      tone: 'purple',
      note: 'Quãng đường chuyến hoàn thành',
    },
  ];
  return (
    <div className="stat-grid">
      {cards.map(({ label, value, Icon, tone, note }) => (
        <section key={label} className="card stat">
          <span className={`stat-icon ${tone}`}>
            <Icon size={21} />
          </span>
          <p className="stat-label">{label}</p>
          <strong>{value}</strong>
          <p className="muted small">{note}</p>
        </section>
      ))}
    </div>
  );
}
export function CashCards({ summary }: { summary: Summary }) {
  return (
    <section className="card">
      <div className="section-heading">
        <h2>
          <Wallet size={21} /> Dòng tiền & công nợ
        </h2>
        <Badge>Tiền thực tế</Badge>
      </div>
      <div className="cash-grid">
        {[
          ['Đã thu', summary.received],
          ['Đã chi', summary.spent],
          ['Dòng tiền ròng', summary.cashNet],
          ['Còn phải thu', summary.receivable],
          ['Hoa hồng chưa trả', summary.unpaidCommission],
        ].map(([label, value]) => (
          <div key={String(label)}>
            <p className="muted small">{String(label)}</p>
            <Money value={value as bigint} signed={label === 'Dòng tiền ròng'} />
          </div>
        ))}
      </div>
      <p className="note">
        Hoàn thành chuyến không đồng nghĩa đã nhận tiền. Thanh toán được ghi riêng tại chi tiết
        chuyến.
      </p>
    </section>
  );
}
