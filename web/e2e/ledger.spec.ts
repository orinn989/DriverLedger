import { test, expect, type Page } from '@playwright/test';
import AxeBuilder from '@axe-core/playwright';

async function open(page: Page) {
  await page.goto('./');
  await expect(page.getByRole('heading', { name: 'Tổng quan', exact: true })).toBeVisible();
  await expect(page.getByRole('button', { name: 'Ghi chuyến mới', exact: true })).toBeEnabled();
}
async function navigate(page: Page, title: string) {
  await page
    .getByRole('navigation', { name: 'Điều hướng chính' })
    .getByRole('link', { name: title, exact: true })
    .click();
  await expect(page.getByRole('heading', { name: title, exact: true })).toBeVisible();
}
async function createTrip(page: Page, name = 'Điểm đón kiểm thử') {
  await page.getByRole('button', { name: 'Ghi chuyến mới', exact: true }).click();
  const dialog = page.getByRole('dialog');
  await dialog.getByRole('textbox', { name: 'Điểm đón', exact: true }).fill(name);
  await dialog.getByRole('textbox', { name: 'Điểm đến', exact: true }).fill('Điểm đến kiểm thử');
  await dialog.getByRole('textbox', { name: 'Giá cước', exact: true }).fill('150000');
  await dialog.getByRole('textbox', { name: 'Hoa hồng', exact: true }).fill('30000');
  await dialog.getByRole('textbox', { name: 'Chi phí đã trả', exact: true }).fill('20000');
  await dialog.getByRole('button', { name: 'Lưu', exact: true }).click();
  await expect(dialog).not.toBeVisible();
}
test.beforeEach(async ({ page }) => {
  page.on('dialog', (dialog) => void dialog.accept());
});
test('trip CRUD persists after reload and dashboard/report totals match', async ({ page }) => {
  await open(page);
  await createTrip(page);
  await expect(page.getByTestId('dashboard-profit')).toContainText('100.000');
  await navigate(page, 'Báo cáo');
  await expect(page.getByTestId('report-profit')).toContainText('100.000');
  await page.reload();
  await expect(page.getByTestId('report-profit')).toContainText('100.000');
  await navigate(page, 'Chuyến xe');
  await page.getByRole('button', { name: /Điểm đón kiểm thử/ }).click();
  await page.getByRole('dialog').getByRole('button', { name: 'Sửa chuyến', exact: true }).click();
  await page
    .getByRole('dialog')
    .getByRole('textbox', { name: 'Điểm đến', exact: true })
    .fill('Điểm đến đã sửa');
  await page.getByRole('dialog').getByRole('button', { name: 'Lưu', exact: true }).click();
  await expect(
    page.getByRole('dialog').getByRole('heading', { name: /Điểm đến đã sửa/ }),
  ).toBeVisible();
  await page.getByRole('dialog').getByRole('button', { name: 'Xóa chuyến', exact: true }).click();
  await expect(page.getByRole('dialog')).not.toBeVisible();
  await page.reload();
  await expect(page.getByRole('button', { name: /Điểm đón kiểm thử/ })).toHaveCount(0);
});
test('invalid payment is retained, partial payout survives relaunch and does not change profit', async ({
  page,
}) => {
  await open(page);
  await createTrip(page);
  await navigate(page, 'Chuyến xe');
  await page.getByRole('button', { name: /Điểm đón kiểm thử/ }).click();
  await page
    .getByRole('dialog')
    .getByRole('button', { name: 'Ghi thanh toán', exact: true })
    .click();
  await page
    .getByRole('dialog')
    .getByRole('textbox', { name: 'Số tiền thanh toán', exact: true })
    .fill('150001');
  await page.getByRole('dialog').getByRole('button', { name: 'Lưu', exact: true }).click();
  await expect(page.getByRole('dialog').getByRole('alert')).toContainText('vượt');
  await expect(
    page.getByRole('dialog').getByRole('textbox', { name: 'Số tiền thanh toán', exact: true }),
  ).toHaveValue('150001');
  await page
    .getByRole('dialog')
    .getByRole('textbox', { name: 'Số tiền thanh toán', exact: true })
    .fill('100000');
  await page.getByRole('dialog').getByRole('button', { name: 'Lưu', exact: true }).click();
  await expect(page.getByTestId('trip-receivable')).toContainText('50.000');
  await page.getByRole('dialog').getByRole('button', { name: 'Đóng', exact: true }).click();
  await navigate(page, 'Tổng quan');
  await expect(page.getByTestId('dashboard-profit')).toContainText('100.000');
  await page.reload();
  await navigate(page, 'Chuyến xe');
  await page.getByRole('button', { name: /Điểm đón kiểm thử/ }).click();
  await expect(page.getByTestId('trip-receivable')).toContainText('50.000');
});
test('vehicle maintenance posts one durable expense and archiving retains history', async ({
  page,
}) => {
  await open(page);
  await navigate(page, 'Cá nhân');
  await page.getByRole('button', { name: 'Thêm xe', exact: true }).click();
  await page.getByRole('dialog').getByLabel('Tên xe', { exact: true }).fill('Xe kiểm thử');
  await page.getByRole('dialog').getByLabel('Biển số', { exact: true }).fill('TEST-01');
  await page.getByRole('dialog').getByRole('button', { name: 'Lưu', exact: true }).click();
  await page.getByRole('button', { name: /Xe kiểm thử/ }).click();
  await page
    .getByRole('dialog')
    .getByRole('button', { name: 'Ghi bảo dưỡng', exact: true })
    .click();
  await page.getByRole('dialog').getByLabel('Nội dung', { exact: true }).fill('Thay dầu kiểm thử');
  await page
    .getByRole('dialog')
    .getByRole('textbox', { name: 'Số tiền', exact: true })
    .fill('200000');
  await page
    .getByRole('dialog')
    .getByLabel('Đồng hồ km lúc bảo dưỡng', { exact: true })
    .fill('100');
  await page.getByRole('dialog').getByRole('button', { name: 'Lưu', exact: true }).click();
  await navigate(page, 'Tổng quan');
  await expect(page.getByTestId('dashboard-profit')).toContainText('-200.000');
  await navigate(page, 'Cá nhân');
  await page.getByRole('button', { name: /Xe kiểm thử/ }).click();
  await expect(page.getByRole('dialog')).toContainText('100 km');
  await page.getByRole('dialog').getByRole('button', { name: 'Lưu trữ xe', exact: true }).click();
  await expect(
    page.getByRole('dialog').getByRole('button', { name: 'Ghi chuyến', exact: true }),
  ).toBeDisabled();
  await expect(page.getByRole('dialog')).toContainText('Thay dầu kiểm thử');
  await page.getByRole('dialog').getByRole('button', { name: 'Đóng', exact: true }).click();
  await page.reload();
  await expect(page.getByRole('button', { name: /Xe kiểm thử/ })).toContainText('Đã lưu trữ');
});
test('backup restore previews before mutation and preserves a recovery copy', async ({ page }) => {
  await open(page);
  await createTrip(page, 'Chuyến gốc');
  await navigate(page, 'Cá nhân');
  const download = page.waitForEvent('download');
  await page.getByRole('button', { name: 'Xuất bản sao JSON', exact: true }).click();
  const file = await download;
  const filePath = await file.path();
  expect(filePath).toBeTruthy();
  await navigate(page, 'Tổng quan');
  await createTrip(page, 'Chuyến bổ sung');
  await expect(page.getByTestId('dashboard-profit')).toContainText('200.000');
  await navigate(page, 'Cá nhân');
  await page.locator('input[type=file]').setInputFiles(filePath!);
  await expect(page.getByRole('dialog', { name: 'Kiểm tra bản khôi phục' })).toBeVisible();
  await page
    .getByRole('dialog')
    .getByRole('combobox', { name: 'Cách khôi phục', exact: true })
    .selectOption('replace');
  await page
    .getByRole('dialog')
    .getByRole('button', { name: 'Khôi phục dữ liệu', exact: true })
    .click();
  await expect(page.getByRole('dialog')).not.toBeVisible();
  await navigate(page, 'Tổng quan');
  await expect(page.getByTestId('dashboard-profit')).toContainText('100.000');
  await navigate(page, 'Cá nhân');
  const recovery = page.waitForEvent('download');
  await page.getByRole('button', { name: 'Xuất bản trước khôi phục', exact: true }).click();
  expect((await recovery).suggestedFilename()).toContain('before-restore');
  await page.locator('input[type=file]').setInputFiles({
    name: 'bad.json',
    mimeType: 'application/json',
    buffer: Buffer.from('{"version":99}'),
  });
  await expect(page.getByRole('alert')).toContainText('Không thể đọc bản sao');
});
test('demo is explicit, read-only and cannot contaminate the live store', async ({ page }) => {
  await open(page);
  await page.getByRole('button', { name: 'Xem dữ liệu mẫu', exact: true }).click();
  await expect(page.getByText('Dữ liệu mẫu, chỉ xem', { exact: false })).toBeVisible();
  await expect(page.getByRole('button', { name: 'Ghi chuyến mới', exact: true })).toBeDisabled();
  await navigate(page, 'Chuyến xe');
  await expect(page.getByRole('button', { name: 'Thêm chuyến', exact: true })).toBeDisabled();
  await page.getByRole('button', { name: 'Về sổ của tôi', exact: true }).click();
  await expect(page.getByTestId('dashboard-profit')).toContainText('0');
  await expect(page.getByText('Chuyến đầu tiên, sổ đầu tiên')).toBeVisible();
  await page.reload();
  await expect(page.getByText('Dữ liệu mẫu, chỉ xem', { exact: false })).toHaveCount(0);
});
test('two tabs cannot overwrite an editor snapshot created before another save', async ({
  page,
  context,
}) => {
  await open(page);
  const other = await context.newPage();
  other.on('dialog', (dialog) => void dialog.accept());
  await open(other);
  for (const [target, name] of [
    [page, 'Chuyến cửa sổ A'],
    [other, 'Chuyến cửa sổ B'],
  ] as const) {
    await target.getByRole('button', { name: 'Ghi chuyến mới', exact: true }).click();
    await target
      .getByRole('dialog')
      .getByRole('textbox', { name: 'Điểm đón', exact: true })
      .fill(name);
    await target
      .getByRole('dialog')
      .getByRole('textbox', { name: 'Điểm đến', exact: true })
      .fill('Điểm đến');
  }
  await page.getByRole('dialog').getByRole('button', { name: 'Lưu', exact: true }).click();
  await other.getByRole('dialog').getByRole('button', { name: 'Lưu', exact: true }).click();
  await expect(other.getByRole('dialog').getByRole('alert')).toContainText('Sổ đã thay đổi');
  await expect(
    other.getByRole('dialog').getByRole('textbox', { name: 'Điểm đón', exact: true }),
  ).toHaveValue('Chuyến cửa sổ B');
  await other
    .getByRole('dialog')
    .getByRole('button', { name: 'Đóng biểu mẫu', exact: true })
    .click();
  await other.reload();
  await navigate(other, 'Chuyến xe');
  await expect(other.getByRole('button', { name: /Chuyến cửa sổ A/ })).toHaveCount(1);
  await expect(other.getByRole('button', { name: /Chuyến cửa sổ B/ })).toHaveCount(0);
});
test('installed app shell and existing ledger work without a network connection', async ({
  page,
  context,
}) => {
  await open(page);
  await createTrip(page, 'Chuyến ngoại tuyến');
  await page.evaluate(async () => {
    await navigator.serviceWorker.ready;
  });
  await page.waitForFunction(() => Boolean(navigator.serviceWorker.controller));
  await expect(page.getByText('Có phiên bản mới của DriveLedger.', { exact: true })).toHaveCount(0);
  await context.setOffline(true);
  await page.reload();
  await expect(page.getByTestId('dashboard-profit')).toContainText('100.000');
  await createTrip(page, 'Ghi khi mất mạng');
  await expect(page.getByTestId('dashboard-profit')).toContainText('200.000');
  await context.setOffline(false);
  await page.reload();
  await expect(page.getByTestId('dashboard-profit')).toContainText('200.000');
});
test('phone/desktop light and dark layouts have no horizontal clipping or axe findings', async ({
  page,
}, info) => {
  await open(page);
  await page.getByRole('button', { name: 'Xem dữ liệu mẫu', exact: true }).click();
  for (const mode of ['light', 'dark']) {
    await navigate(page, 'Cá nhân');
    await page
      .getByRole('button', { name: mode === 'light' ? 'Sáng' : 'Tối', exact: true })
      .click();
    await navigate(page, 'Tổng quan');
    await expect(page.getByTestId('dashboard-profit')).toBeVisible();
    expect(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1)).toBe(
      true,
    );
    const results = await new AxeBuilder({ page }).withTags(['wcag2a', 'wcag2aa']).analyze();
    expect(results.violations).toEqual([]);
    await page.screenshot({ path: info.outputPath(`dashboard-${mode}.png`), fullPage: true });
    await navigate(page, 'Cá nhân');
    expect(
      (await new AxeBuilder({ page }).withTags(['wcag2a', 'wcag2aa']).analyze()).violations,
    ).toEqual([]);
    await page.screenshot({ path: info.outputPath(`settings-${mode}.png`), fullPage: true });
  }
});
test('large text preserves scroll access above the bottom navigation', async ({ page }, info) => {
  await open(page);
  await page.evaluate(() => (document.documentElement.style.fontSize = '200%'));
  await expect(page.getByRole('button', { name: 'Ghi chuyến mới', exact: true })).toBeVisible();
  expect(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1)).toBe(
    true,
  );
  await navigate(page, 'Cá nhân');
  await page
    .getByRole('button', { name: 'Xuất bản sao JSON', exact: true })
    .scrollIntoViewIfNeeded();
  await expect(
    page.getByRole('button', { name: 'Xuất bản sao JSON', exact: true }),
  ).toBeInViewport();
  await page.screenshot({ path: info.outputPath('settings-large-text.png'), fullPage: true });
});

test('category and independent expense edits reconcile reports, CSV and durable deletion', async ({
  page,
}) => {
  await open(page);
  await navigate(page, 'Cá nhân');
  await page.getByRole('button', { name: 'Thêm', exact: true }).click();
  await page
    .getByRole('dialog')
    .getByRole('textbox', { name: 'Tên danh mục', exact: true })
    .fill('Nhiên liệu kiểm thử');
  await page.getByRole('dialog').getByRole('button', { name: 'Lưu', exact: true }).click();
  await navigate(page, 'Thu chi');
  await page.getByRole('button', { name: 'Thêm thu chi', exact: true }).click();
  await page
    .getByRole('dialog')
    .getByRole('textbox', { name: 'Nội dung', exact: true })
    .fill('Đổ xăng kiểm thử');
  await page
    .getByRole('dialog')
    .getByRole('textbox', { name: 'Số tiền', exact: true })
    .fill('45000');
  await page
    .getByRole('dialog')
    .getByRole('combobox', { name: 'Danh mục', exact: true })
    .selectOption({ label: 'Nhiên liệu kiểm thử' });
  await page.getByRole('dialog').getByRole('button', { name: 'Lưu', exact: true }).click();
  await navigate(page, 'Tổng quan');
  await expect(page.getByTestId('dashboard-profit')).toContainText('-45.000');
  await navigate(page, 'Báo cáo');
  await expect(page.getByTestId('report-profit')).toContainText('-45.000');
  const download = page.waitForEvent('download');
  await page.getByRole('button', { name: 'Xuất CSV', exact: true }).click();
  expect((await download).suggestedFilename()).toMatch(/\.csv$/);
  await navigate(page, 'Cá nhân');
  await page.getByRole('button', { name: /Nhiên liệu kiểm thử/ }).click();
  await page.getByRole('dialog').getByRole('button', { name: 'Xóa', exact: true }).click();
  await navigate(page, 'Thu chi');
  await expect(page.getByRole('button', { name: /Đổ xăng kiểm thử/ })).toContainText(
    'Chưa phân loại',
  );
  await page.getByRole('button', { name: /Đổ xăng kiểm thử/ }).click();
  await page
    .getByRole('dialog')
    .getByRole('textbox', { name: 'Số tiền', exact: true })
    .fill('50000');
  await page.getByRole('dialog').getByRole('button', { name: 'Lưu', exact: true }).click();
  await expect(page.getByRole('dialog')).not.toBeVisible();
  await page.reload();
  await navigate(page, 'Tổng quan');
  await expect(page.getByTestId('dashboard-profit')).toContainText('-50.000');
  await navigate(page, 'Thu chi');
  await page.getByRole('button', { name: /Đổ xăng kiểm thử/ }).click();
  await page.getByRole('dialog').getByRole('button', { name: 'Xóa', exact: true }).click();
  await expect(page.getByRole('dialog')).not.toBeVisible();
  await page.reload();
  await navigate(page, 'Tổng quan');
  await expect(page.getByTestId('dashboard-profit')).toContainText('0');
});

test('vehicle deadlines persist, appear on dashboard and leave reminders when completed', async ({
  page,
}) => {
  await open(page);
  await navigate(page, 'Cá nhân');
  await page.getByRole('button', { name: 'Thêm xe', exact: true }).click();
  await page
    .getByRole('dialog')
    .getByRole('textbox', { name: 'Tên xe', exact: true })
    .fill('Xe nhắc hạn');
  await page.getByRole('dialog').getByRole('button', { name: 'Lưu', exact: true }).click();
  await page.getByRole('button', { name: /Xe nhắc hạn/ }).click();
  await page.getByRole('dialog').getByRole('button', { name: 'Thêm hạn', exact: true }).click();
  await page
    .getByRole('dialog')
    .getByRole('textbox', { name: 'Tên hạn cần nhớ', exact: true })
    .fill('Gia hạn bảo hiểm kiểm thử');
  await page.getByRole('dialog').getByRole('button', { name: 'Lưu', exact: true }).click();
  await page.getByRole('dialog').getByRole('button', { name: 'Đóng', exact: true }).click();
  await navigate(page, 'Tổng quan');
  await expect(page.getByRole('button', { name: /Gia hạn bảo hiểm kiểm thử/ })).toBeVisible();
  await page.reload();
  await page.getByRole('button', { name: /Gia hạn bảo hiểm kiểm thử/ }).click();
  await page
    .getByRole('dialog')
    .getByRole('button', { name: /Gia hạn bảo hiểm kiểm thử/ })
    .click();
  await page
    .getByRole('dialog')
    .getByRole('checkbox', { name: 'Đã xử lý hạn này', exact: true })
    .check();
  await page.getByRole('dialog').getByRole('button', { name: 'Lưu', exact: true }).click();
  await expect(
    page.getByRole('dialog').getByRole('button', { name: /Gia hạn bảo hiểm kiểm thử/ }),
  ).toContainText('Đã xử lý');
  await page.getByRole('dialog').getByRole('button', { name: 'Đóng', exact: true }).click();
  await navigate(page, 'Tổng quan');
  await expect(page.getByRole('button', { name: /Gia hạn bảo hiểm kiểm thử/ })).toHaveCount(0);
});
