import { beforeEach, afterEach, describe, it, expect, vi } from 'vitest';
import { IDBFactory, IDBObjectStore } from 'fake-indexeddb';
import { emptyLedger, type Ledger } from '../domain/models';
let repository: typeof import('./repository');
const tx = (title: string): Ledger => ({
  ...emptyLedger(),
  transactions: [
    {
      id: crypto.randomUUID(),
      title,
      kind: 'expense',
      amount: '100000',
      date: '2026-12-24T03:00:00Z',
      categoryId: null,
      vehicleId: null,
      maintenance: null,
    },
  ],
});
beforeEach(async () => {
  vi.resetModules();
  vi.stubGlobal('indexedDB', new IDBFactory());
  repository = await import('./repository');
});
afterEach(() => {
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});
describe('async durable local ledger', () => {
  it('preserves malformed stored data and exposes the raw recovery without resetting it', async () => {
    const malformed = { revision: 'broken', ledger: { schemaVersion: 99, note: 'keep me' } };
    await new Promise<void>((resolve, reject) => {
      const request = indexedDB.open('driverledger-web-v1', 1);
      request.onupgradeneeded = () => request.result.createObjectStore('data');
      request.onsuccess = () => {
        const db = request.result;
        const transaction = db.transaction('data', 'readwrite');
        transaction.objectStore('data').put(malformed, 'live');
        transaction.oncomplete = () => {
          db.close();
          resolve();
        };
        transaction.onerror = () => reject(transaction.error);
      };
      request.onerror = () => reject(request.error);
    });
    await expect(repository.readLedger()).rejects.toThrow('giữ nguyên');
    expect(await repository.readRecovery(true)).toEqual(malformed.ledger);
    await expect(repository.readLedger()).rejects.toThrow('giữ nguyên');
  });
  it('reports unavailable IndexedDB instead of substituting a writable empty store', async () => {
    vi.stubGlobal('indexedDB', undefined);
    await expect(repository.readLedger()).rejects.toThrow('chưa cho phép');
    await expect(repository.writeLedger(tx('Cannot save'), 'empty')).rejects.toThrow(
      'chưa cho phép',
    );
  });
  it('starts empty, reopens durable data and atomically preserves pre-restore recovery', async () => {
    const initial = await repository.readLedger();
    expect(initial.ledger).toEqual(emptyLedger());
    const first = await repository.writeLedger(tx('Đã lưu'), initial.revision);
    vi.resetModules();
    repository = await import('./repository');
    expect((await repository.readLedger()).ledger).toEqual(first.ledger);
    const next = await repository.writeLedger(emptyLedger(), first.revision, true);
    expect((await repository.readLedger()).ledger).toEqual(emptyLedger());
    expect(await repository.readRecovery()).toEqual(first.ledger);
    expect(next.revision).not.toBe(first.revision);
  });
  it('rejects stale previews and concurrent writers without overwriting the winner', async () => {
    const base = await repository.readLedger();
    const candidates = [tx('A'), tx('B')];
    const results = await Promise.allSettled(
      candidates.map((value) => repository.writeLedger(value, base.revision)),
    );
    expect(results.filter((v) => v.status === 'fulfilled')).toHaveLength(1);
    expect(results.filter((v) => v.status === 'rejected')).toHaveLength(1);
    const stored = await repository.readLedger();
    const before = structuredClone(stored);
    await expect(repository.writeLedger(emptyLedger(), base.revision, true)).rejects.toThrow(
      'thay đổi',
    );
    expect(await repository.readLedger()).toEqual(before);
    expect(await repository.readRecovery()).toBeNull();
  });
  it('rolls back recovery and live replacement if the real store put throws', async () => {
    const original = await repository.writeLedger(tx('Giữ nguyên'), 'empty');
    const put = IDBObjectStore.prototype.put;
    vi.spyOn(IDBObjectStore.prototype, 'put').mockImplementation(function (
      this: IDBObjectStore,
      value: unknown,
      key?: IDBValidKey,
    ) {
      if (key === 'live') throw new DOMException('Quota reached', 'QuotaExceededError');
      return put.call(this, value, key);
    });
    await expect(repository.writeLedger(emptyLedger(), original.revision, true)).rejects.toThrow(
      'giữ nguyên',
    );
    expect(await repository.readLedger()).toEqual(original);
    expect(await repository.readRecovery()).toBeNull();
  });
});
