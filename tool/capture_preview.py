"""Capture the locally served Flutter build. Requires Playwright and Chromium.

python -m pip install playwright
python -m playwright install chromium
python tool/capture_preview.py
"""
import argparse
import asyncio
from pathlib import Path
from playwright.async_api import async_playwright

ROOT = Path(__file__).resolve().parent.parent
parser = argparse.ArgumentParser()
parser.add_argument('--browser-channel', default=None, help='For example, msedge for an installed Microsoft Edge.')
arguments = parser.parse_args()

async def main():
    output = ROOT / 'docs'
    output.mkdir(exist_ok=True)
    async with async_playwright() as playwright:
        browser = await playwright.chromium.launch(channel=arguments.browser_channel)
        errors = []
        for name, width, height in [('desktop', 1440, 1050), ('mobile', 390, 844)]:
            page = await browser.new_page(viewport={'width': width, 'height': height}, device_scale_factor=1)
            page.on('pageerror', lambda error: errors.append(str(error)))
            await page.goto('http://127.0.0.1:8765', wait_until='networkidle')
            await page.locator('flt-glass-pane').wait_for(state='attached')
            await page.wait_for_timeout(1800)
            await page.screenshot(path=str(output / f'preview-{name}.png'))
            print(f'Captured {name}: {width} x {height}')
            await page.close()
        await browser.close()
        if errors:
            raise RuntimeError('\n'.join(errors))
        print('Web smoke check passed: no uncaught browser errors.')

asyncio.run(main())
