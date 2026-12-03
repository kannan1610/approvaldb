import fs from 'node:fs';
import path from 'node:path';
import { defineConfig } from '@playwright/test';

// Load .env from root or frontend/.env if present so CF_BASE_URL and CF_BACKEND_URL work without dotenv.
for (const envCandidate of ['.env', path.join('frontend', '.env')]) {
  const envPath = path.resolve(process.cwd(), envCandidate);
  if (!fs.existsSync(envPath)) continue;
  for (const line of fs.readFileSync(envPath, 'utf8').split(/\r?\n/)) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith('#')) continue;
    const eqIndex = trimmed.indexOf('=');
    if (eqIndex === -1) continue;
    const key = trimmed.slice(0, eqIndex).trim();
    const value = trimmed.slice(eqIndex + 1).trim();
    if (!(key in process.env)) {
      process.env[key] = value;
    }
  }
}

const baseURL = process.env.CF_BASE_URL || 'http://localhost:5173';

export default defineConfig({
  testDir: './tests',
  fullyParallel: false,
  workers: 1,
  retries: 1,
  timeout: 90000,
  expect: {
    timeout: 15000
  },
  reporter: [
    ['list'],
    ['html', { outputFolder: 'playwright-report', open: 'never' }],
    ['json', { outputFile: 'test-results/results.json' }]
  ],
  use: {
    baseURL,
    viewport: { width: 1366, height: 800 },
    headless: false,
    ignoreHTTPSErrors: true,
    actionTimeout: 15000,
    navigationTimeout: 25000,
    launchOptions: {
      slowMo: 250
    },
    trace: 'retain-on-failure',
    screenshot: 'only-on-failure',
    video: 'retain-on-failure'
  },
  projects: [
    {
      name: 'chrome',
      use: {
        browserName: 'chromium',
        channel: 'chrome',
        headless: false
      }
    }
  ]
});
