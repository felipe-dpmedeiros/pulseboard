import { test, expect } from '@playwright/test';

const APP_URL = 'http://localhost:5000';

test.describe('PulseBoard App Tests', () => {
  
  test.beforeEach(async ({ page }) => {
    await page.goto(APP_URL);
  });

  test('dashboard loads with greeting', async ({ page }) => {
    await page.waitForTimeout(2000);
    const greeting = await page.locator('text=/Good [A-Z][a-z]+/').first();
    await expect(greeting).toBeVisible({ timeout: 10000 });
  });

  test('dashboard shows stats cards', async ({ page }) => {
    await page.waitForTimeout(2000);
    const totalTasks = page.locator('text=Total Tasks');
    const completed = page.locator('text=Completed');
    const pending = page.locator('text=Pending');
    const productivity = page.locator('text=Productivity');
    
    await expect(totalTasks).toBeVisible();
    await expect(completed).toBeVisible();
    await expect(pending).toBeVisible();
    await expect(productivity).toBeVisible();
  });

  test('can navigate to tasks screen', async ({ page }) => {
    const viewTasksButton = page.locator('text=View Tasks');
    await expect(viewTasksButton).toBeVisible();
    await viewTasksButton.click();
    await page.waitForTimeout(1500);
    
    const myTasksHeader = page.locator('text=My Tasks');
    await expect(myTasksHeader).toBeVisible({ timeout: 5000 });
  });

  test('tasks list shows mock data', async ({ page }) => {
    await page.locator('text=View Tasks').click();
    await page.waitForTimeout(1500);
    
    const flutterCourseTask = page.locator('text=Complete Flutter course');
    const reviewPRsTask = page.locator('text=Review pull requests');
    
    await expect(flutterCourseTask).toBeVisible({ timeout: 5000 });
    await expect(reviewPRsTask).toBeVisible({ timeout: 5000 });
  });

  test('can create new task', async ({ page }) => {
    const newTaskButton = page.locator('text=New Task');
    await expect(newTaskButton).toBeVisible();
    await newTaskButton.click();
    await page.waitForTimeout(1500);
    
    const newTaskHeader = page.locator('text=New Task');
    await expect(newTaskHeader).toBeVisible({ timeout: 3000 });
    
    const titleInput = page.locator('input').first();
    await titleInput.fill('Test Task from Playwright');
    
    const createButton = page.locator('text=Create Task');
    await expect(createButton).toBeVisible();
    await createButton.click();
    await page.waitForTimeout(2000);
  });

  test('search functionality works', async ({ page }) => {
    await page.locator('text=View Tasks').click();
    await page.waitForTimeout(1500);
    
    const searchInput = page.locator('input[placeholder*="Search"]');
    await searchInput.fill('Flutter');
    await page.waitForTimeout(1000);
    
    const flutterTask = page.locator('text=Flutter');
    await expect(flutterTask).toBeVisible({ timeout: 3000 });
  });

  test('filter chips are visible', async ({ page }) => {
    await page.locator('text=View Tasks').click();
    await page.waitForTimeout(1500);
    
    const allFilter = page.locator('text=All');
    const activeFilter = page.locator('text=Active');
    const completedFilter = page.locator('text=Completed');
    
    await expect(allFilter).toBeVisible();
    await expect(activeFilter).toBeVisible();
    await expect(completedFilter).toBeVisible();
  });

  test('app title is PulseBoard', async ({ page }) => {
    await expect(page).toHaveTitle(/PulseBoard/i, { timeout: 5000 });
  });

  test('quick actions are visible on dashboard', async ({ page }) => {
    const quickActions = page.locator('text=Quick Actions');
    await expect(quickActions).toBeVisible({ timeout: 5000 });
    
    const viewTasksBtn = page.locator('text=View Tasks');
    await expect(viewTasksBtn).toBeVisible();
    
    const newTaskBtn = page.locator('text=New Task');
    await expect(newTaskBtn).toBeVisible();
  });

  test('all screens are accessible', async ({ page }) => {
    await expect(page.locator('text=/Good [A-Z][a-z]+/')).toBeVisible();
    
    await page.locator('text=View Tasks').click();
    await expect(page.locator('text=My Tasks')).toBeVisible({ timeout: 3000 });
    
    await page.goBack();
    await page.waitForTimeout(500);
    await page.locator('text=New Task').click();
    await expect(page.locator('text=Title')).toBeVisible({ timeout: 3000 });
  });

  test('greeting changes based on time of day', async ({ page }) => {
    const hour = new Date().getHours();
    let expectedGreeting;
    
    if (hour < 12) {
      expectedGreeting = 'Good Morning';
    } else if (hour < 18) {
      expectedGreeting = 'Good Afternoon';
    } else {
      expectedGreeting = 'Good Evening';
    }
    
    const greetingElement = page.locator(`text=${expectedGreeting}`);
    await expect(greetingElement).toBeVisible({ timeout: 5000 });
  });

  test('priority selector shows all options', async ({ page }) => {
    await page.locator('text=New Task').click();
    await page.waitForTimeout(1000);
    
    const lowPriority = page.locator('text=Low');
    const mediumPriority = page.locator('text=Medium');
    const highPriority = page.locator('text=High');
    
    await expect(lowPriority).toBeVisible();
    await expect(mediumPriority).toBeVisible();
    await expect(highPriority).toBeVisible();
  });

  test('app loads within acceptable time', async ({ page }) => {
    const startTime = Date.now();
    
    await page.goto(APP_URL);
    await page.waitForSelector('text=/Good [A-Z][a-z]+/', { timeout: 15000 });
    
    const loadTime = Date.now() - startTime;
    console.log(`App loaded in ${loadTime}ms`);
    expect(loadTime).toBeLessThan(15000);
  });

  test('responsive design works', async ({ page }) => {
    const viewports = [
      { width: 375, height: 667 },
      { width: 768, height: 1024 },
      { width: 1920, height: 1080 },
    ];
    
    for (const viewport of viewports) {
      await page.setViewportSize(viewport);
      await page.waitForTimeout(500);
      await expect(page.locator('text=/Good [A-Z][a-z]+/')).toBeVisible({ timeout: 3000 });
    }
  });

  test('navigation breadcrumbs work correctly', async ({ page }) => {
    await expect(page.locator('text=/Good [A-Z][a-z]+/')).toBeVisible();
    
    await page.locator('text=View Tasks').click();
    await expect(page.url()).toContain('/tasks');
    
    await page.goBack();
    await expect(page.url()).not.toContain('/tasks');
  });

  test('app handles rapid navigation', async ({ page }) => {
    for (let i = 0; i < 3; i++) {
      await page.locator('text=View Tasks').click();
      await page.waitForTimeout(200);
      await page.goBack();
      await page.waitForTimeout(200);
    }
    
    await expect(page.locator('text=/Good [A-Z][a-z]+/')).toBeVisible({ timeout: 3000 });
  });
});