import { emptyLedger, type Ledger, type StoredLedger } from '../domain/models';
import { validate } from '../domain/ledger';
const DATABASE = 'driverledger-web-v1';
let pending: Promise<IDBDatabase> | undefined;
const channel =
  typeof window !== 'undefined' && typeof BroadcastChannel !== 'undefined'
    ? new BroadcastChannel('driverledger-changes')
    : null;
export class StaleLedgerError extends Error {
  constructor() {
    super(
      'Sổ đã thay đổi ở cửa sổ khác. Dữ liệu vừa nhập vẫn được giữ. Đóng biểu mẫu, tải lại sổ rồi kiểm tra trước khi lưu lại.',
    );
  }
}
function database(): Promise<IDBDatabase> {
  if (!globalThis.indexedDB)
    return Promise.reject(
      new Error(
        'Trình duyệt chưa cho phép lưu dữ liệu. Hãy mở bằng Safari/Chrome thường và thử lại.',
      ),
    );
  return (pending ??= new Promise((resolve, reject) => {
    let finished = false;
    const request = indexedDB.open(DATABASE, 1);
    const fail = () => {
      if (!finished) {
        finished = true;
        pending = undefined;
        reject(
          new Error(
            'Không thể mở sổ cục bộ. Dữ liệu cũ chưa bị xóa. Đóng các cửa sổ DriveLedger khác và thử lại.',
          ),
        );
      }
    };
    request.onupgradeneeded = () => {
      if (!request.result.objectStoreNames.contains('data'))
        request.result.createObjectStore('data');
    };
    request.onerror = fail;
    request.onblocked = fail;
    request.onsuccess = () => {
      if (finished) {
        request.result.close();
        return;
      }
      finished = true;
      const db = request.result;
      db.onversionchange = () => {
        db.close();
        pending = undefined;
      };
      resolve(db);
    };
  }));
}
export async function readLedger(): Promise<StoredLedger> {
  const db = await database();
  const value = await new Promise<StoredLedger | undefined>((resolve, reject) => {
    const transaction = db.transaction('data', 'readonly');
    const request = transaction.objectStore('data').get('live');
    request.onsuccess = () => resolve(request.result);
    request.onerror = () =>
      reject(new Error('Không thể đọc sổ trên trình duyệt. Hãy thử tải lại.'));
  });
  if (!value) return { revision: 'empty', ledger: emptyLedger() };
  try {
    validate(value.ledger);
    if (typeof value.revision !== 'string') throw new Error();
    return value;
  } catch {
    throw new Error(
      'Sổ lưu trên trình duyệt không đúng định dạng. Dữ liệu được giữ nguyên; bạn có thể xuất bản thô để khôi phục.',
    );
  }
}
export async function writeLedger(
  ledger: Ledger,
  expectedRevision: string,
  preserveRecovery = false,
): Promise<StoredLedger> {
  validate(ledger);
  const db = await database();
  const next: StoredLedger = { revision: crypto.randomUUID(), ledger: structuredClone(ledger) };
  await new Promise<void>((resolve, reject) => {
    let reason: Error | null = null;
    const transaction = db.transaction('data', 'readwrite');
    const store = transaction.objectStore('data');
    const request = store.get('live');
    request.onsuccess = () => {
      try {
        const current = request.result as StoredLedger | undefined;
        if ((current?.revision ?? 'empty') !== expectedRevision) {
          reason = new StaleLedgerError();
          transaction.abort();
          return;
        }
        if (preserveRecovery)
          store.put(current ?? { revision: 'empty', ledger: emptyLedger() }, 'recovery');
        store.put(next, 'live');
      } catch {
        reason = new Error(
          'Không thể lưu: bộ nhớ có thể đã đầy hoặc bị chặn. Sổ cũ được giữ nguyên.',
        );
        transaction.abort();
      }
    };
    transaction.oncomplete = () => resolve();
    transaction.onerror = () => {
      reason ??= new Error(
        'Không thể lưu: bộ nhớ có thể đã đầy hoặc bị chặn. Sổ cũ được giữ nguyên.',
      );
    };
    transaction.onabort = () =>
      reject(reason ?? new Error('Không thể lưu sổ. Dữ liệu vừa nhập vẫn được giữ để thử lại.'));
  });
  channel?.postMessage({ revision: next.revision });
  return next;
}
export async function readRecovery(raw = false): Promise<Ledger | null> {
  const db = await database();
  return new Promise((resolve, reject) => {
    const request = db
      .transaction('data')
      .objectStore('data')
      .get(raw ? 'live' : 'recovery');
    request.onsuccess = () => resolve(request.result?.ledger ?? null);
    request.onerror = () => reject(new Error('Không đọc được bản khôi phục cục bộ.'));
  });
}
export function watchChanges(onChange: () => void) {
  if (!channel) return () => {};
  const handler = () => onChange();
  channel.addEventListener('message', handler);
  return () => channel.removeEventListener('message', handler);
}
export async function persistenceStatus() {
  try {
    return (await navigator.storage?.persisted?.()) ?? false;
  } catch {
    return false;
  }
}
export async function requestPersistence() {
  try {
    return (await navigator.storage?.persist?.()) ?? false;
  } catch {
    return false;
  }
}
