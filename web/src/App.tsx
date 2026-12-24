import { useCallback, useEffect, useMemo, useRef, useState, type ReactNode } from 'react';
import {
  LayoutDashboard,
  CarFront,
  Wallet,
  ChartNoAxesCombined,
  Settings as SettingsIcon,
  Plus,
  Check,
  ShieldCheck,
  WifiOff,
  FlaskConical,
  X,
  Sun,
  Moon,
  Monitor,
  Download,
  Upload,
  Smartphone,
  RefreshCw,
  Archive,
  Pencil,
  Tag,
  CalendarClock,
  HardDrive,
  CircleHelp,
  Trash2,
  LoaderCircle,
} from 'lucide-react';
import {
  type Ledger,
  type StoredLedger,
  type Trip,
  type Transaction,
  type Vehicle,
  type Category,
  type Deadline,
  type CommissionMode,
  accountingDate,
  platformNames,
  statusNames,
  emptyLedger,
} from './domain/models';
import { balance, deleteTrip, report, validate } from './domain/ledger';
import { vnd, amount, add, number } from './domain/money';
import {
  day,
  displayDate,
  daysRemaining,
  intervalFor,
  nowISO,
  instantMs,
  type Interval,
} from './domain/calendar';
import { demoLedger } from './domain/demo';
import {
  encodeBackup,
  decodeBackup,
  mergeBackup,
  exportCSV,
  MAX_BACKUP_BYTES,
} from './domain/backup';
import {
  readLedger,
  writeLedger,
  watchChanges,
  readRecovery,
  persistenceStatus,
  requestPersistence,
} from './storage/repository';
import { download } from './storage/download';
import { Modal, Badge, Money, Empty, FormDialog, errorText } from './ui/common';
import {
  TripEditor,
  TransactionEditor,
  PaymentEditor,
  VehicleEditor,
  CategoryEditor,
  DeadlineEditor,
} from './ui/editors';
import { Dashboard, Trips, Transactions, Reports, TripRow, TransactionRow } from './ui/views';

type Tab = 'dashboard' | 'trips' | 'transactions' | 'reports' | 'settings';
type Edit = { base: StoredLedger };
type Overlay =
  | ({ kind: 'trip'; record?: Trip; vehicleId?: string } & Edit)
  | ({
      kind: 'transaction';
      record?: Transaction;
      vehicleId?: string;
      maintenance?: boolean;
    } & Edit)
  | ({ kind: 'vehicle'; record?: Vehicle } & Edit)
  | ({ kind: 'category'; record?: Category } & Edit)
  | ({ kind: 'deadline'; record?: Deadline; vehicleId: string } & Edit)
  | ({ kind: 'payment'; trip: Trip; mode: CommissionMode } & Edit)
  | { kind: 'tripDetail'; id: string }
  | { kind: 'vehicleDetail'; id: string }
  | ({ kind: 'restore'; incoming: Ledger } & Edit);
const tabs: { id: Tab; title: string; Icon: typeof LayoutDashboard }[] = [
  { id: 'dashboard', title: 'Tổng quan', Icon: LayoutDashboard },
  { id: 'trips', title: 'Chuyến xe', Icon: CarFront },
  { id: 'transactions', title: 'Thu chi', Icon: Wallet },
  { id: 'reports', title: 'Báo cáo', Icon: ChartNoAxesCombined },
  { id: 'settings', title: 'Cá nhân', Icon: SettingsIcon },
];
const safeSetting = (key: string, fallback = '') => {
  try {
    return localStorage.getItem(key) ?? fallback;
  } catch {
    return fallback;
  }
};
const setSetting = (key: string, value: string) => {
  try {
    localStorage.setItem(key, value);
  } catch {
    /* Display settings never replace the ledger store. */
  }
};
function useWebApp() {
  const [offline, setOffline] = useState(!navigator.onLine);
  const [ready, setReady] = useState(false);
  const [waiting, setWaiting] = useState<ServiceWorker | null>(null);
  const updating = useRef(false);
  useEffect(() => {
    const change = () => setOffline(!navigator.onLine);
    addEventListener('online', change);
    addEventListener('offline', change);
    let disposed = false;
    if ('serviceWorker' in navigator && import.meta.env.PROD)
      navigator.serviceWorker
        .register(`${import.meta.env.BASE_URL}sw.js`, {
          scope: import.meta.env.BASE_URL,
          updateViaCache: 'none',
        })
        .then((registration) => {
          if (disposed) return;
          if (registration.active) setReady(true);
          if (registration.waiting) setWaiting(registration.waiting);
          registration.onupdatefound = () => {
            const worker = registration.installing;
            if (worker)
              worker.onstatechange = () => {
                if (worker.state === 'installed') {
                  if (registration.waiting && registration.active) setWaiting(registration.waiting);
                  else setReady(true);
                }
              };
          };
          navigator.serviceWorker.ready.then(() => {
            if (!disposed) setReady(true);
          });
        })
        .catch(() => {
          if (!disposed) setReady(false);
        });
    const onControl = () => {
      if (updating.current) location.reload();
    };
    navigator.serviceWorker?.addEventListener('controllerchange', onControl);
    return () => {
      disposed = true;
      removeEventListener('online', change);
      removeEventListener('offline', change);
      navigator.serviceWorker?.removeEventListener('controllerchange', onControl);
    };
  }, []);
  return {
    offline,
    ready,
    waiting: Boolean(waiting),
    update: () => {
      if (waiting) {
        updating.current = true;
        waiting.postMessage('SKIP_WAITING');
      }
    },
  };
}
export default function App() {
  const [tab, setTab] = useState<Tab>(() =>
    tabs.some((v) => v.id === location.hash.slice(1))
      ? (location.hash.slice(1) as Tab)
      : 'dashboard',
  );
  const [live, setLive] = useState<StoredLedger | null>(null);
  const [loadError, setLoadError] = useState('');
  const [loading, setLoading] = useState(true);
  const [demo, setDemo] = useState(false);
  const [asOf, setAsOf] = useState(nowISO);
  const [overlay, setOverlay] = useState<Overlay | null>(null);
  const [toast, setToast] = useState<{ id: number; text: string; error?: boolean } | null>(null);
  const [theme, setTheme] = useState(safeSetting('driverledger-theme', 'system'));
  const [persistent, setPersistent] = useState(false);
  const [busy, setBusy] = useState(false);
  const writing = useRef(false);
  const generation = useRef(0);
  const fileInput = useRef<HTMLInputElement>(null);
  const web = useWebApp();
  const navRef = useRef<HTMLElement>(null);
  const notify = (text: string, error = false) => setToast({ id: Date.now(), text, error });
  const reload = useCallback(async () => {
    if (writing.current) return;
    const attempt = ++generation.current;
    setLoading(true);
    try {
      const data = await readLedger();
      if (attempt !== generation.current) return;
      setLive(data);
      setLoadError('');
    } catch (error) {
      if (attempt === generation.current) setLoadError(errorText(error));
    } finally {
      if (attempt === generation.current) setLoading(false);
    }
  }, []);
  useEffect(() => {
    void reload();
    void persistenceStatus().then(setPersistent);
    const stop = watchChanges(() => {
      void reload();
    });
    const focus = () => {
      void reload();
      setAsOf(nowISO());
    };
    addEventListener('focus', focus);
    const clock = setInterval(() => setAsOf(nowISO()), 60000);
    return () => {
      stop();
      removeEventListener('focus', focus);
      clearInterval(clock);
    };
  }, [reload]);
  useEffect(() => {
    const change = () => {
      const value = location.hash.slice(1);
      if (tabs.some((v) => v.id === value)) setTab(value as Tab);
    };
    addEventListener('hashchange', change);
    return () => removeEventListener('hashchange', change);
  }, []);
  useEffect(() => {
    if (!toast) return;
    const timeout = setTimeout(() => setToast(null), 6500);
    return () => clearTimeout(timeout);
  }, [toast?.id]);
  useEffect(() => {
    document.documentElement.dataset.theme = theme;
    setSetting('driverledger-theme', theme);
  }, [theme]);
  useEffect(() => {
    const listener = (event: BeforeUnloadEvent) => {
      if (overlay && !['tripDetail', 'vehicleDetail'].includes(overlay.kind))
        event.preventDefault();
    };
    addEventListener('beforeunload', listener);
    return () => removeEventListener('beforeunload', listener);
  }, [overlay]);
  useEffect(() => {
    const node = navRef.current;
    if (!node) return;
    const observer = new ResizeObserver(() =>
      document.documentElement.style.setProperty(
        '--nav-height',
        `${node.getBoundingClientRect().height}px`,
      ),
    );
    observer.observe(node);
    return () => observer.disconnect();
  }, []);
  const effectiveDark =
    theme === 'dark' || (theme === 'system' && matchMedia('(prefers-color-scheme: dark)').matches);
  const sample = useMemo(() => (demo ? demoLedger(asOf) : null), [demo, day(asOf)]);
  const ledger = sample ?? live?.ledger ?? emptyLedger();
  const readonly = demo || !live || Boolean(loadError);
  const navigate = (value: string) => {
    location.hash = value;
    setTab(value as Tab);
    window.scrollTo({ top: 0 });
  };
  const current = () => {
    if (readonly || !live) throw new Error('Tắt chế độ demo và mở sổ cục bộ để chỉnh sửa.');
    return live;
  };
  const commit = async (next: Ledger, revision: string, recovery = false) => {
    if (demo) throw new Error('Tắt chế độ demo để chỉnh sửa sổ của bạn.');
    if (writing.current) throw new Error('Đang lưu một thay đổi. Vui lòng chờ.');
    writing.current = true;
    generation.current++;
    setLoading(false);
    setBusy(true);
    try {
      const saved = await writeLedger(next, revision, recovery);
      setLive(saved);
      setLoadError('');
      return saved;
    } finally {
      writing.current = false;
      setBusy(false);
    }
  };
  const save = async (next: Ledger, revision: string) => {
    await commit(next, revision);
    if (overlay?.kind === 'payment') setOverlay({ kind: 'tripDetail', id: overlay.trip.id });
    else if (overlay?.kind === 'trip' && overlay.record)
      setOverlay({ kind: 'tripDetail', id: overlay.record.id });
    else if (overlay?.kind === 'deadline')
      setOverlay({ kind: 'vehicleDetail', id: overlay.vehicleId });
    else setOverlay(null);
    notify('Đã lưu trên trình duyệt này.');
  };
  const action = async (work: () => Promise<void>) => {
    try {
      await work();
    } catch (error) {
      notify(errorText(error), true);
    }
  };
  const openTrip = (trip: Trip) => setOverlay({ kind: 'tripDetail', id: trip.id });
  const openVehicle = (vehicle: Vehicle) => setOverlay({ kind: 'vehicleDetail', id: vehicle.id });
  const addTrip = (vehicleId?: string) => setOverlay({ kind: 'trip', base: current(), vehicleId });
  const addTransaction = (vehicleId?: string, maintenance?: boolean) =>
    setOverlay({ kind: 'transaction', base: current(), vehicleId, maintenance });
  const openTransaction = (tx: Transaction) => {
    if (!readonly) setOverlay({ kind: 'transaction', base: current(), record: tx });
  };
  const exportReport = (interval: Interval, data = ledger) => {
    try {
      download(
        exportCSV(data, interval),
        `DriveLedger${demo ? '-demo' : ''}-${day(interval.start)}.csv`,
        'text/csv',
      );
      notify('Đã tạo CSV. Chọn nơi lưu file trong trình duyệt.');
    } catch (error) {
      notify(errorText(error), true);
    }
  };
  const exportJSON = () => {
    try {
      const data = current();
      download(encodeBackup(data.ledger), `DriveLedger-backup-${day(asOf)}.json`);
      setSetting('driverledger-last-export', asOf);
      notify('Đã tạo bản sao JSON. Hãy giữ file ở nơi bạn tin cậy.');
    } catch (error) {
      notify(errorText(error), true);
    }
  };
  const pickBackup = async (file: File) => {
    const base = current();
    setBusy(true);
    try {
      if (file.size > MAX_BACKUP_BYTES) throw new Error('File vượt giới hạn 50 MB.');
      const incoming = decodeBackup(await file.text());
      setOverlay({ kind: 'restore', incoming, base });
    } catch (error) {
      notify(errorText(error), true);
    } finally {
      setBusy(false);
    }
  };
  const toggleDemo = (value: boolean) => {
    setOverlay(null);
    setDemo(value);
    navigate('dashboard');
  };
  const tripDetail =
    overlay?.kind === 'tripDetail' ? ledger.trips.find((v) => v.id === overlay.id) : undefined;
  const vehicleDetail =
    overlay?.kind === 'vehicleDetail'
      ? ledger.vehicles.find((v) => v.id === overlay.id)
      : undefined;
  return (
    <div className="app-shell">
      <a
        className="skip-link"
        href="#main"
        onClick={(event) => {
          event.preventDefault();
          document.getElementById('main')?.focus();
        }}
      >
        Bỏ qua điều hướng
      </a>
      <aside className="sidebar">
        <a href="#dashboard" className="brand">
          <span className="brand-mark">
            <CarFront size={26} />
          </span>
          <span>
            DriveLedger<small>SỔ TÀI XẾ</small>
          </span>
        </a>
        <nav ref={navRef} aria-label="Điều hướng chính">
          {tabs.map(({ id, title, Icon }) => (
            <a
              key={id}
              href={`#${id}`}
              aria-current={tab === id ? 'page' : undefined}
              className={tab === id ? 'active' : ''}
            >
              <Icon size={22} />
              <span>{title}</span>
            </a>
          ))}
        </nav>
        <div className="sidebar-note">
          <ShieldCheck size={21} />
          <div>
            <strong>Sổ của riêng bạn</strong>
            <p>
              Lưu trên trình duyệt.
              <br />
              Không cần tài khoản.
            </p>
          </div>
        </div>
      </aside>
      <div className="workspace">
        <header className="topbar">
          <a href="#dashboard" className="mobile-brand">
            <CarFront size={23} />
            <span>DriveLedger</span>
          </a>
          <p className="topbar-title">Một cuốn sổ. Rõ từng chuyến.</p>
          <div className="topbar-status">
            <span className={`save-indicator ${busy || loading || loadError ? 'pending' : ''}`}>
              {busy || loading ? (
                <LoaderCircle size={16} className="spin" />
              ) : web.offline ? (
                <WifiOff size={16} />
              ) : (
                <Check size={16} />
              )}
              <span>
                {busy
                  ? 'Đang lưu'
                  : loading
                    ? 'Đang mở sổ'
                    : loadError
                      ? 'Chưa mở được sổ'
                      : demo
                        ? 'Đang xem mẫu'
                        : web.offline
                          ? 'Ngoại tuyến'
                          : 'Lưu trên máy'}
              </span>
            </span>
            <button
              className="icon-button"
              aria-label={effectiveDark ? 'Đổi sang giao diện sáng' : 'Đổi sang giao diện tối'}
              onClick={() => setTheme(effectiveDark ? 'light' : 'dark')}
            >
              {effectiveDark ? <Sun size={20} /> : <Moon size={20} />}
            </button>
          </div>
        </header>
        <main id="main" className="main" tabIndex={-1}>
          {demo && (
            <div className="demo-banner">
              <FlaskConical size={19} />
              <span>
                <strong>Chế độ demo</strong> · Dữ liệu mẫu, chỉ xem
              </span>
              <button className="text-button" onClick={() => toggleDemo(false)}>
                Về sổ của tôi
              </button>
            </div>
          )}
          {web.waiting && (
            <div className="info-banner">
              <RefreshCw size={18} />
              <span>Có phiên bản mới của DriveLedger.</span>
              <button
                className="text-button"
                disabled={Boolean(overlay) || busy}
                onClick={web.update}
              >
                Cập nhật
              </button>
            </div>
          )}
          {!demo && loading && !live ? (
            <div className="loading">
              <LoaderCircle className="spin" size={27} />
              <p>Đang mở sổ của bạn…</p>
            </div>
          ) : !demo && loadError ? (
            <section className="card">
              <Empty
                title="Chưa thể mở sổ cục bộ"
                description={loadError}
                action={
                  <>
                    <button className="button primary" onClick={() => void reload()}>
                      Thử mở lại
                    </button>
                    <button
                      className="button secondary"
                      onClick={() =>
                        void action(async () => {
                          const raw = await readRecovery(true);
                          if (!raw) throw new Error('Không tìm thấy dữ liệu thô.');
                          download(
                            JSON.stringify(
                              { format: 'driverledger-web-raw', ledger: raw },
                              null,
                              2,
                            ),
                            'DriveLedger-raw-recovery.json',
                          );
                        })
                      }
                    >
                      Xuất dữ liệu thô
                    </button>
                  </>
                }
              />
            </section>
          ) : tab === 'dashboard' ? (
            <Dashboard
              ledger={ledger}
              asOf={asOf}
              readonly={readonly}
              addTrip={() => addTrip()}
              addTransaction={() => addTransaction()}
              openTrip={openTrip}
              openTransaction={openTransaction}
              openVehicle={openVehicle}
              navigate={navigate}
              enableDemo={() => toggleDemo(true)}
            />
          ) : tab === 'trips' ? (
            <Trips
              ledger={ledger}
              readonly={readonly}
              addTrip={() => addTrip()}
              openTrip={openTrip}
            />
          ) : tab === 'transactions' ? (
            <Transactions
              ledger={ledger}
              readonly={readonly}
              addTransaction={() => addTransaction()}
              openTransaction={openTransaction}
            />
          ) : tab === 'reports' ? (
            <Reports ledger={ledger} asOf={asOf} exportReport={exportReport} />
          ) : (
            <SettingsPage
              ledger={ledger}
              demo={demo}
              readonly={readonly}
              toggleDemo={toggleDemo}
              theme={theme}
              setTheme={setTheme}
              persistent={persistent}
              requestPersistent={() =>
                void action(async () => {
                  const enabled = await requestPersistence();
                  setPersistent(enabled);
                  notify(
                    enabled
                      ? 'Trình duyệt đã cho phép lưu trữ bền vững. Vẫn nên giữ bản sao JSON.'
                      : 'Trình duyệt chưa cấp lưu trữ bền vững. Bạn vẫn dùng sổ được; hãy giữ bản sao JSON.',
                  );
                })
              }
              offlineReady={web.ready}
              addVehicle={() => setOverlay({ kind: 'vehicle', base: current() })}
              openVehicle={openVehicle}
              addCategory={() => setOverlay({ kind: 'category', base: current() })}
              editCategory={(record) => setOverlay({ kind: 'category', base: current(), record })}
              exportJSON={exportJSON}
              importJSON={() => fileInput.current?.click()}
              exportRecovery={() =>
                void action(async () => {
                  const recovery = await readRecovery();
                  if (!recovery) throw new Error('Chưa có bản trước khôi phục trên máy.');
                  download(encodeBackup(recovery), 'DriveLedger-before-restore.json');
                  notify('Đã tạo file bản trước khôi phục.');
                })
              }
              exportCSV={() => exportReport(intervalFor('month', asOf))}
              lastExport={safeSetting('driverledger-last-export')}
            />
          )}
          <footer className="app-footer">
            <span>DriveLedger · Sổ tài xế</span>
            <span>Dữ liệu trên thiết bị · Giờ Việt Nam</span>
          </footer>
        </main>
      </div>
      <input
        ref={fileInput}
        className="sr-only"
        tabIndex={-1}
        type="file"
        accept="application/json,.json"
        aria-label="Chọn bản sao JSON"
        onChange={(event) => {
          const file = event.target.files?.[0];
          event.target.value = '';
          if (file) void pickBackup(file);
        }}
      />
      {toast && (
        <div
          className={`toast ${toast.error ? 'toast-error' : ''}`}
          role={toast.error ? 'alert' : 'status'}
        >
          <span>{toast.error ? null : <Check size={18} />}</span>
          <p>{toast.text}</p>
          <button
            className="icon-button"
            aria-label="Đóng thông báo"
            onClick={() => setToast(null)}
          >
            <X size={18} />
          </button>
        </div>
      )}
      {overlay?.kind === 'trip' && (
        <TripEditor
          key={`trip-${overlay.record?.id ?? 'new'}`}
          {...overlay}
          save={save}
          close={() => setOverlay(null)}
        />
      )}
      {overlay?.kind === 'transaction' && (
        <TransactionEditor
          key={`tx-${overlay.record?.id ?? 'new'}`}
          {...overlay}
          save={save}
          close={() => setOverlay(null)}
        />
      )}
      {overlay?.kind === 'vehicle' && (
        <VehicleEditor {...overlay} save={save} close={() => setOverlay(null)} />
      )}
      {overlay?.kind === 'category' && (
        <CategoryEditor {...overlay} save={save} close={() => setOverlay(null)} />
      )}
      {overlay?.kind === 'deadline' && (
        <DeadlineEditor {...overlay} save={save} close={() => setOverlay(null)} />
      )}
      {overlay?.kind === 'payment' && (
        <PaymentEditor
          {...overlay}
          save={save}
          close={() => setOverlay({ kind: 'tripDetail', id: overlay.trip.id })}
        />
      )}
      {tripDetail && (
        <TripDetail
          trip={tripDetail}
          ledger={ledger}
          readonly={readonly}
          close={() => setOverlay(null)}
          edit={() => setOverlay({ kind: 'trip', base: current(), record: tripDetail })}
          addPayment={(mode) =>
            setOverlay({ kind: 'payment', base: current(), trip: tripDetail, mode })
          }
          deletePayment={(paymentId) =>
            void action(async () => {
              if (!confirm('Xóa lần thanh toán này?')) return;
              const base = current();
              await commit(
                {
                  ...base.ledger,
                  payments: base.ledger.payments.filter((v) => v.id !== paymentId),
                },
                base.revision,
              );
              notify('Đã xóa lần thanh toán.');
            })
          }
          setMode={(mode) =>
            void action(async () => {
              const base = current();
              const next = {
                ...base.ledger,
                settlements: [
                  ...base.ledger.settlements.filter((v) => v.tripId !== tripDetail.id),
                  { tripId: tripDetail.id, mode },
                ],
              };
              validate(next);
              await commit(next, base.revision);
              notify('Đã cập nhật cách trả hoa hồng.');
            })
          }
          remove={() =>
            void action(async () => {
              if (!confirm('Xóa chuyến xe và các thanh toán liên quan?')) return;
              const base = current();
              await commit(deleteTrip(base.ledger, tripDetail.id), base.revision);
              setOverlay(null);
              notify('Đã xóa chuyến xe.');
            })
          }
        />
      )}
      {vehicleDetail && (
        <VehicleDetail
          vehicle={vehicleDetail}
          ledger={ledger}
          asOf={asOf}
          readonly={readonly}
          close={() => setOverlay(null)}
          edit={() => setOverlay({ kind: 'vehicle', base: current(), record: vehicleDetail })}
          addTrip={() => addTrip(vehicleDetail.id)}
          addExpense={(maintenance) => addTransaction(vehicleDetail.id, maintenance)}
          openTrip={openTrip}
          openTransaction={openTransaction}
          deadline={(record) =>
            setOverlay({ kind: 'deadline', base: current(), vehicleId: vehicleDetail.id, record })
          }
          archive={() =>
            void action(async () => {
              const base = current();
              await commit(
                {
                  ...base.ledger,
                  vehicles: base.ledger.vehicles.map((v) =>
                    v.id === vehicleDetail.id ? { ...v, archived: !v.archived } : v,
                  ),
                },
                base.revision,
              );
              notify(
                vehicleDetail.archived
                  ? 'Đã khôi phục xe.'
                  : 'Đã lưu trữ xe; lịch sử vẫn được giữ.',
              );
            })
          }
        />
      )}
      {overlay?.kind === 'restore' && (
        <RestorePreview
          incoming={overlay.incoming}
          base={overlay.base}
          close={() => setOverlay(null)}
          restore={async (next) => {
            await commit(next, overlay.base.revision, true);
            setOverlay(null);
            notify('Đã khôi phục sổ. Bản trước khi thay được giữ cục bộ.');
          }}
        />
      )}{' '}
    </div>
  );
}

function SettingsPage({
  ledger,
  demo,
  readonly,
  toggleDemo,
  theme,
  setTheme,
  persistent,
  requestPersistent,
  offlineReady,
  addVehicle,
  openVehicle,
  addCategory,
  editCategory,
  exportJSON,
  importJSON,
  exportRecovery,
  exportCSV,
  lastExport,
}: {
  ledger: Ledger;
  demo: boolean;
  readonly: boolean;
  toggleDemo: (v: boolean) => void;
  theme: string;
  setTheme: (v: string) => void;
  persistent: boolean;
  requestPersistent: () => void;
  offlineReady: boolean;
  addVehicle: () => void;
  openVehicle: (v: Vehicle) => void;
  addCategory: () => void;
  editCategory: (v: Category) => void;
  exportJSON: () => void;
  importJSON: () => void;
  exportRecovery: () => void;
  exportCSV: () => void;
  lastExport: string;
}) {
  return (
    <>
      <div className="page-heading">
        <div>
          <p className="eyebrow">THIẾT LẬP SỔ</p>
          <h1>Cá nhân</h1>
          <p className="muted">Phương tiện, dữ liệu và cách bạn dùng sổ</p>
        </div>
      </div>
      <section className="card">
        <div className="setting-row">
          <span className="record-icon purple">
            <FlaskConical size={22} />
          </span>
          <div className="record-body">
            <h2>Chế độ demo</h2>
            <p className="muted small">Khám phá bằng dữ liệu mẫu, tách riêng sổ thật.</p>
          </div>
          <label className="switch">
            <input
              type="checkbox"
              aria-label="Chế độ demo"
              checked={demo}
              onChange={(e) => toggleDemo(e.target.checked)}
            />
            <span />
          </label>
        </div>
      </section>
      <section className="card">
        <div className="section-heading">
          <h2>
            <CarFront size={21} /> Phương tiện
          </h2>
          <button className="text-button" disabled={readonly} onClick={addVehicle}>
            <Plus size={17} /> Thêm xe
          </button>
        </div>
        {ledger.vehicles.length ? (
          ledger.vehicles.map((vehicle) => (
            <button className="record-row" onClick={() => openVehicle(vehicle)} key={vehicle.id}>
              <span className="record-icon blue">
                <CarFront size={21} />
              </span>
              <span className="record-body">
                <strong>{vehicle.name}</strong>
                <span className="record-meta">
                  {vehicle.plate || 'Chưa ghi biển số'} · {number(amount(vehicle.odometer))} km
                </span>
              </span>
              <Badge tone={vehicle.archived ? 'neutral' : 'green'}>
                {vehicle.archived ? 'Đã lưu trữ' : 'Đang dùng'}
              </Badge>
            </button>
          ))
        ) : (
          <p className="quiet-empty">Thêm xe để theo dõi chi phí, bảo dưỡng và các hạn cần nhớ.</p>
        )}
      </section>
      <section className="card">
        <div className="section-heading">
          <h2>
            <Tag size={21} /> Danh mục thu chi
          </h2>
          <button className="text-button" disabled={readonly} onClick={addCategory}>
            <Plus size={17} /> Thêm
          </button>
        </div>
        {ledger.categories.length ? (
          <div className="category-grid">
            {ledger.categories.map((category) => (
              <button
                key={category.id}
                className="category-item"
                onClick={() => editCategory(category)}
                disabled={readonly}
              >
                <span>
                  <strong>{category.name}</strong>
                  <small>{category.kind === 'income' ? 'Khoản thu' : 'Khoản chi'}</small>
                </span>
                <Pencil size={17} />
              </button>
            ))}
          </div>
        ) : (
          <p className="quiet-empty">Tạo danh mục như nhiên liệu, cầu đường hoặc thu nhập khác.</p>
        )}
      </section>
      <section className="card">
        <div className="section-heading">
          <h2>
            <HardDrive size={21} /> Sao lưu & khôi phục
          </h2>
          <Badge tone="green">Lưu trên máy</Badge>
        </div>
        <p className="muted">
          Sổ chỉ nằm trên trình duyệt này. Hãy giữ bản sao JSON trước khi đổi điện thoại, xóa dữ
          liệu trang web hoặc chuyển trình duyệt.
        </p>
        <div className="backup-actions">
          <button className="button primary" disabled={readonly} onClick={exportJSON}>
            <Download size={18} /> Xuất bản sao JSON
          </button>
          <button className="button secondary" disabled={readonly} onClick={importJSON}>
            <Upload size={18} /> Khôi phục từ file
          </button>
          <button className="button ghost" disabled={readonly} onClick={exportRecovery}>
            Xuất bản trước khôi phục
          </button>
          <button className="button ghost" onClick={exportCSV}>
            CSV tháng này
          </button>
        </div>
        <p className="note">
          JSON dùng để khôi phục toàn bộ sổ; CSV dùng để xem báo cáo. File xuất chứa dữ liệu riêng
          tư và không được mã hóa.
        </p>
        {lastExport && <p className="note">Lần tạo bản sao: {displayDate(lastExport)}</p>}
        <div className="storage-status">
          <ShieldCheck size={19} />
          <span>
            {persistent
              ? 'Trình duyệt đã cấp lưu trữ bền vững.'
              : 'Chưa được cấp lưu trữ bền vững.'}
          </span>
          {!persistent && (
            <button className="text-button" onClick={requestPersistent}>
              Yêu cầu giữ dữ liệu
            </button>
          )}
        </div>
      </section>
      <section className="card">
        <div className="section-heading">
          <h2>
            <Smartphone size={21} /> Dùng như ứng dụng
          </h2>
          <Badge tone={offlineReady ? 'green' : 'neutral'}>
            {offlineReady ? 'Sẵn sàng ngoại tuyến' : 'Cần mở online lần đầu'}
          </Badge>
        </div>
        <ol className="install-steps">
          <li>Mở địa chỉ DriveLedger bằng Safari trên iPhone.</li>
          <li>
            Nhấn <strong>Chia sẻ</strong>, chọn <strong>Thêm vào Màn hình chính</strong>.
          </li>
          <li>Mở biểu tượng DriveLedger để dùng sổ. Giữ bản sao JSON định kỳ.</li>
        </ol>
        <p className="note">
          Trên Android, dùng menu trình duyệt và chọn Cài đặt ứng dụng hoặc Thêm vào màn hình chính.
          Dữ liệu không tự đồng bộ giữa các trình duyệt hay thiết bị.
        </p>
      </section>
      <section className="card">
        <div className="section-heading">
          <h2>Giao diện</h2>
        </div>
        <div className="theme-options">
          {[
            { value: 'system', text: 'Theo máy', Icon: Monitor },
            { value: 'light', text: 'Sáng', Icon: Sun },
            { value: 'dark', text: 'Tối', Icon: Moon },
          ].map(({ value, text, Icon }) => (
            <button
              className={`theme-option ${theme === value ? 'selected' : ''}`}
              aria-pressed={theme === value}
              key={value}
              onClick={() => setTheme(value)}
            >
              <Icon size={20} />
              {text}
            </button>
          ))}
        </div>
      </section>
      <p className="footnote">
        VND nguyên đồng · Ngày giờ Việt Nam · Không cần tài khoản Apple hay máy chủ riêng.
      </p>
    </>
  );
}
function TripDetail({
  trip,
  ledger,
  readonly,
  close,
  edit,
  addPayment,
  deletePayment,
  setMode,
  remove,
}: {
  trip: Trip;
  ledger: Ledger;
  readonly: boolean;
  close: () => void;
  edit: () => void;
  addPayment: (mode: CommissionMode) => void;
  deletePayment: (id: string) => void;
  setMode: (mode: CommissionMode) => void;
  remove: () => void;
}) {
  const due = balance(trip, ledger.payments, ledger.settlements);
  const vehicle = ledger.vehicles.find((v) => v.id === trip.vehicleId);
  const payments = ledger.payments
    .filter((v) => v.tripId === trip.id)
    .sort((a, b) => instantMs(b.date) - instantMs(a.date));
  return (
    <Modal title="Chi tiết chuyến xe" onClose={close}>
      <div className="modal-body">
        <div className="detail-title">
          <Badge tone={trip.status === 'completed' ? 'green' : 'neutral'}>
            {statusNames[trip.status]}
          </Badge>
          <h3>
            {trip.start} <span className="route-arrow">→</span> {trip.destination}
          </h3>
          <p className="muted">
            {platformNames[trip.platform]} · {displayDate(trip.startedAt)}
          </p>
          {vehicle && (
            <p className="muted">
              {vehicle.name} · {vehicle.plate}
            </p>
          )}
        </div>
        <div className="detail-grid">
          {[
            ['Giá cước', trip.fare],
            ['Tiền boa', trip.tip],
            ['Hoa hồng', trip.commission],
            ['Chi phí đã trả', trip.additionalExpense],
          ].map(([name, value]) => (
            <div key={name}>
              <p className="muted small">{name}</p>
              <Money value={value} />
            </div>
          ))}
          <div>
            <p className="muted small">Quãng đường</p>
            <strong>{trip.distance === null ? 'Chưa ghi' : `${number(trip.distance)} km`}</strong>
          </div>
          <div>
            <p className="muted small">Hoàn thành</p>
            <strong>
              {trip.status === 'completed' ? displayDate(accountingDate(trip)) : 'Chưa hoàn thành'}
            </strong>
          </div>
        </div>
        {trip.status === 'completed' && (
          <>
            <h3 className="form-section">Thanh toán & công nợ</h3>
            <label className="field">
              <span className="field-label">Cách trả hoa hồng</span>
              <select
                value={due.mode}
                disabled={readonly}
                onChange={(e) => setMode(e.target.value as CommissionMode)}
              >
                <option value="separate">Trả hoa hồng riêng</option>
                <option value="withheld">Khấu trừ vào tiền nhận</option>
              </select>
            </label>
            <div className="detail-grid balance-grid">
              <div>
                <p className="muted small">Đã nhận</p>
                <Money value={due.received} />
              </div>
              <div>
                <p className="muted small">Còn phải thu</p>
                <strong data-testid="trip-receivable">{vnd(due.receivable)}</strong>
              </div>
              <div>
                <p className="muted small">Hoa hồng đã trả</p>
                <Money value={due.commissionPaid} />
              </div>
              <div>
                <p className="muted small">Hoa hồng còn phải trả</p>
                <Money value={due.unpaidCommission} />
              </div>
            </div>
            <button
              className="button secondary"
              disabled={readonly || (due.receivable === 0n && due.unpaidCommission === 0n)}
              onClick={() => addPayment(due.mode)}
            >
              <Plus size={18} /> Ghi thanh toán
            </button>
            {payments.length ? (
              <div className="payment-list">
                {payments.map((value) => (
                  <div className="value-row" key={value.id}>
                    <span>
                      {value.kind === 'payout' ? 'Nhận tiền chuyến' : 'Trả hoa hồng'}
                      <small>{displayDate(value.date)}</small>
                    </span>
                    <Money value={value.amount} />
                    <button
                      className="icon-button danger"
                      aria-label={`Xóa thanh toán ${vnd(value.amount)}`}
                      disabled={readonly}
                      onClick={() => deletePayment(value.id)}
                    >
                      <Trash2 size={18} />
                    </button>
                  </div>
                ))}
              </div>
            ) : (
              <p className="note">
                Chưa ghi lần thanh toán nào. Lợi nhuận vẫn tính theo chuyến hoàn thành.
              </p>
            )}
          </>
        )}
      </div>
      <footer className="modal-footer">
        <button className="button danger ghost" disabled={readonly} onClick={remove}>
          Xóa chuyến
        </button>
        <span className="spacer" />
        <button className="button secondary" onClick={close}>
          Đóng
        </button>
        <button className="button primary" disabled={readonly} onClick={edit}>
          <Pencil size={17} /> Sửa chuyến
        </button>
      </footer>
    </Modal>
  );
}
function VehicleDetail({
  vehicle,
  ledger,
  asOf,
  readonly,
  close,
  edit,
  addTrip,
  addExpense,
  openTrip,
  openTransaction,
  deadline,
  archive,
}: {
  vehicle: Vehicle;
  ledger: Ledger;
  asOf: string;
  readonly: boolean;
  close: () => void;
  edit: () => void;
  addTrip: () => void;
  addExpense: (maintenance: boolean) => void;
  openTrip: (v: Trip) => void;
  openTransaction: (v: Transaction) => void;
  deadline: (v?: Deadline) => void;
  archive: () => void;
}) {
  const summary = report(ledger, intervalFor('month', asOf), vehicle.id);
  const costs = ledger.transactions
    .filter((v) => v.vehicleId === vehicle.id)
    .sort((a, b) => instantMs(b.date) - instantMs(a.date));
  const trips = ledger.trips
    .filter((v) => v.vehicleId === vehicle.id)
    .sort((a, b) => instantMs(b.startedAt) - instantMs(a.startedAt));
  const deadlines = ledger.deadlines
    .filter((v) => v.vehicleId === vehicle.id)
    .sort((a, b) => a.dueDate.localeCompare(b.dueDate));
  return (
    <Modal
      title={vehicle.name}
      subtitle={`${vehicle.plate || 'Chưa ghi biển số'} · ${number(amount(vehicle.odometer))} km`}
      onClose={close}
    >
      <div className="modal-body">
        <div className="section-heading">
          <Badge tone={vehicle.archived ? 'neutral' : 'green'}>
            {vehicle.archived ? 'Đã lưu trữ' : 'Đang sử dụng'}
          </Badge>
          <button className="text-button" onClick={edit} disabled={readonly}>
            <Pencil size={16} /> Sửa thông tin
          </button>
        </div>
        <div className="detail-grid">
          <div>
            <p className="muted small">Lợi nhuận tháng này</p>
            <Money value={summary.profit} signed />
          </div>
          <div>
            <p className="muted small">Chi phí & hoa hồng</p>
            <Money value={summary.costs} />
          </div>
          <div>
            <p className="muted small">Chuyến hoàn thành</p>
            <strong>{number(summary.trips)}</strong>
          </div>
          <div>
            <p className="muted small">Còn phải thu</p>
            <Money value={summary.receivable} />
          </div>
        </div>
        <div className="button-row">
          <button
            className="button primary"
            disabled={readonly || vehicle.archived}
            onClick={addTrip}
          >
            <Plus size={17} /> Ghi chuyến
          </button>
          <button
            className="button secondary"
            disabled={readonly || vehicle.archived}
            onClick={() => addExpense(true)}
          >
            Ghi bảo dưỡng
          </button>
          <button
            className="button ghost"
            disabled={readonly || vehicle.archived}
            onClick={() => addExpense(false)}
          >
            Ghi chi phí xe
          </button>
        </div>
        <div className="section-heading section-space">
          <h3>
            <CalendarClock size={19} /> Hạn cần nhớ
          </h3>
          <button
            className="text-button"
            disabled={readonly || vehicle.archived}
            onClick={() => deadline()}
          >
            Thêm hạn
          </button>
        </div>
        {deadlines.length ? (
          deadlines.map((value) => {
            const days = daysRemaining(value.dueDate, asOf);
            return (
              <button
                key={value.id}
                className="record-row"
                disabled={readonly}
                onClick={() => deadline(value)}
              >
                <span className="record-body">
                  <strong>{value.title}</strong>
                  <span className="record-meta">{displayDate(value.dueDate, false)}</span>
                </span>
                <Badge tone={value.completed ? 'green' : days < 0 ? 'red' : 'orange'}>
                  {value.completed
                    ? 'Đã xử lý'
                    : days < 0
                      ? `Quá ${-days} ngày`
                      : `Còn ${days} ngày`}
                </Badge>
              </button>
            );
          })
        ) : (
          <p className="quiet-empty">Chưa ghi hạn phương tiện.</p>
        )}
        <h3 className="form-section">Chi phí & bảo dưỡng gần đây</h3>
        {costs.length ? (
          costs
            .slice(0, 10)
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
          <p className="quiet-empty">Chưa có chi phí gắn với xe.</p>
        )}
        <h3 className="form-section">Chuyến gần đây</h3>
        {trips.length ? (
          trips
            .slice(0, 5)
            .map((trip) => (
              <TripRow key={trip.id} trip={trip} ledger={ledger} onClick={() => openTrip(trip)} />
            ))
        ) : (
          <p className="quiet-empty">Chưa có chuyến gắn với xe.</p>
        )}
        <p className="note">
          Các tổng theo xe chỉ gồm bản ghi đã gán cho xe này. Bảo dưỡng tính chi phí một lần từ
          khoản chi.
        </p>
      </div>
      <footer className="modal-footer">
        <button className="button ghost" disabled={readonly} onClick={archive}>
          <Archive size={17} />
          {vehicle.archived ? 'Khôi phục xe' : 'Lưu trữ xe'}
        </button>
        <span className="spacer" />
        <button className="button secondary" onClick={close}>
          Đóng
        </button>
      </footer>
    </Modal>
  );
}
function RestorePreview({
  incoming,
  base,
  close,
  restore,
}: {
  incoming: Ledger;
  base: StoredLedger;
  close: () => void;
  restore: (ledger: Ledger) => Promise<void>;
}) {
  const [mode, setMode] = useState('merge');
  const rows = [
    ['Chuyến xe', base.ledger.trips.length, incoming.trips.length],
    ['Thu chi', base.ledger.transactions.length, incoming.transactions.length],
    ['Thanh toán', base.ledger.payments.length, incoming.payments.length],
    ['Phương tiện', base.ledger.vehicles.length, incoming.vehicles.length],
    ['Danh mục', base.ledger.categories.length, incoming.categories.length],
    ['Hạn xe', base.ledger.deadlines.length, incoming.deadlines.length],
  ];
  return (
    <FormDialog
      title="Kiểm tra bản khôi phục"
      dirty={false}
      onClose={close}
      saveLabel="Khôi phục dữ liệu"
      onSave={async () => {
        if (
          !confirm(
            mode === 'replace'
              ? 'Thay thế toàn bộ sổ hiện tại bằng dữ liệu trong file? Bản trước khi thay sẽ được giữ cục bộ.'
              : 'Gộp dữ liệu, lấy nội dung từ file cho các mã trùng nhau?',
          )
        )
          return;
        const next = mode === 'replace' ? incoming : mergeBackup(base.ledger, incoming);
        await restore(next);
      }}
    >
      <div className="table-scroll">
        <table>
          <caption>Số bản ghi đã kiểm tra hợp lệ</caption>
          <thead>
            <tr>
              <th>Loại dữ liệu</th>
              <th>Trên máy</th>
              <th>Trong file</th>
            </tr>
          </thead>
          <tbody>
            {rows.map(([name, current, next]) => (
              <tr key={String(name)}>
                <th scope="row">{name}</th>
                <td>{String(current)}</td>
                <td>{String(next)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <label className="field">
        <span className="field-label">Cách khôi phục</span>
        <select value={mode} onChange={(e) => setMode(e.target.value)}>
          <option value="merge">Gộp theo mã, ưu tiên nội dung file</option>
          <option value="replace">Thay thế toàn bộ sổ</option>
        </select>
      </label>
      <p className="note">
        Gộp giữ bản ghi ngoài file, nhưng có thể bị từ chối nếu liên kết xung đột. Trước khi ghi,
        ứng dụng giữ một bản khôi phục cục bộ và kiểm tra sổ có đổi kể từ lúc bạn chọn file không.
      </p>
    </FormDialog>
  );
}
