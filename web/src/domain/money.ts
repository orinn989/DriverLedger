export const MAX_VND = 9_223_372_036_854_775_807n;
export function amount(value: unknown): bigint {
  if (typeof value !== 'string' || !/^(0|[1-9]\d*)$/.test(value))
    throw new Error('Số tiền phải là số đồng nguyên không âm.');
  if (value.length > 19) throw new Error('Số tiền vượt giới hạn Int64.');
  const result = BigInt(value);
  if (result > MAX_VND) throw new Error('Số tiền vượt giới hạn Int64.');
  return result;
}
export function inputAmount(value: string): string {
  const text = value.trim();
  if (text.length > 64) throw new Error('Số tiền vượt giới hạn Int64.');
  if (!/^(\d+|\d{1,3}(\.\d{3})+)$/.test(text))
    throw new Error('Nhập số đồng nguyên, ví dụ 150000 hoặc 150.000.');
  const digits = text.replaceAll('.', '').replace(/^0+(?=\d)/, '');
  if (digits.length > 19) throw new Error('Số tiền vượt giới hạn Int64.');
  const normalized = BigInt(digits).toString();
  amount(normalized);
  return normalized;
}
export function add(...values: bigint[]): bigint {
  let result = 0n;
  for (const value of values) {
    if (value < 0n || value > MAX_VND || result > MAX_VND - value)
      throw new Error('Tổng số tiền vượt giới hạn Int64. Dữ liệu chưa được lưu.');
    result += value;
  }
  return result;
}
const currency = new Intl.NumberFormat('vi-VN', {
  style: 'currency',
  currency: 'VND',
  maximumFractionDigits: 0,
});
export const vnd = (value: bigint | string) =>
  currency.format(typeof value === 'string' ? amount(value) : value);
export const number = (value: number | bigint) =>
  new Intl.NumberFormat('vi-VN', { maximumFractionDigits: 1 }).format(value);
