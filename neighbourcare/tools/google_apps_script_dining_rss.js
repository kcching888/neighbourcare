/**
 * NeighbourCare - Calgary Dining & Food News RSS Cache (Google Apps Script)
 *
 * Setup:
 * 1. Open Google Sheets -> create a new spreadsheet.
 * 2. Go to Extensions -> Apps Script, delete any starter code, and paste this file.
 * 3. Run `refreshDiningNews()` once (grant permissions when prompted).
 * 4. Run `installHourlyTrigger()` once to auto-refresh every 60 minutes.
 * 5. Publish data for the Flutter app (choose either):
 *    - Option A (recommended JSON): Deploy -> New deployment -> Web app
 *      Execute as: Me | Who has access: Anyone -> copy the `/exec` URL.
 *    - Option B (CSV): File -> Share -> Publish to web -> select `DiningNews` tab -> CSV.
 * 6. Paste that URL into `neighbourcare/env.json` as `"DINING_NEWS_SHEET_URL"`.
 */

const DINING_SHEET_NAME = 'DiningNews';
const MAX_ITEMS = 50;

const FEEDS = [
  {
    name: 'Curiocity Calgary',
    url: 'https://curiocity.com/feed/calgary',
    filterByFood: true,
  },
  {
    name: 'CBC Calgary',
    url: 'https://www.cbc.ca/webfeed/rss/rss-canada-calgary',
    filterByFood: true,
  },
  {
    name: 'Avenue Calgary',
    // Avenue Calgary blocks direct automated RSS requests (HTTP 403), so we
    // read its food/restaurant headlines via Google News RSS instead.
    url: 'https://news.google.com/rss/search?q=site:avenuecalgary.com+calgary+restaurant+OR+food+OR+dining&hl=en-CA&gl=CA&ceid=CA:en',
    filterByFood: false,
  },
  {
    name: 'Calgary Food News',
    url: 'https://news.google.com/rss/search?q=calgary+new+restaurant+OR+dining+OR+food&hl=en-CA&gl=CA&ceid=CA:en',
    filterByFood: false,
  },
];

const FOOD_KEYWORDS =
  /\b(food|eat|eats|eating|dining|dine|restaurant|restaurants|cafe|cafes|coffee|bakery|bakeries|brunch|lunch|dinner|menu|pizza|ramen|sushi|taco|tacos|burger|burgers|cheese|chef|kitchen|patio|cocktail|cocktails|wine|brewery|breweries|beer|dessert|desserts|ice cream|matcha|noodle|noodles|bbq|steak|culinary|tasting|bistro|eatery)\b/i;

function refreshDiningNews() {
  const ss = SpreadsheetApp.getActiveSpreadsheet();
  let sheet = ss.getSheetByName(DINING_SHEET_NAME);
  if (!sheet) {
    sheet = ss.insertSheet(DINING_SHEET_NAME);
  }

  const seenLinks = new Set();
  const collected = [];

  for (const feed of FEEDS) {
    try {
      const response = UrlFetchApp.fetch(feed.url, {
        muteHttpExceptions: true,
        followRedirects: true,
        headers: {
          'User-Agent': 'Mozilla/5.0 (compatible; NeighbourCareRSS/1.0)',
          Accept: 'application/rss+xml, application/xml, text/xml',
        },
      });

      if (response.getResponseCode() !== 200) {
        Logger.log(`Skipped ${feed.name}: HTTP ${response.getResponseCode()}`);
        continue;
      }

      const xml = XmlService.parse(response.getContentText());
      const root = xml.getRootElement();
      const channel = root.getChild('channel');
      if (!channel) continue;

      const items = channel.getChildren('item');
      for (const item of items) {
        const title = cleanText_(item.getChildText('title') || '');
        const link = (item.getChildText('link') || '').trim();
        const pubDateRaw = (item.getChildText('pubDate') || '').trim();

        if (!title || !link || seenLinks.has(link)) continue;
        if (feed.filterByFood && !FOOD_KEYWORDS.test(title)) continue;

        const parsedDate = pubDateRaw ? new Date(pubDateRaw) : null;
        const isoDate =
          parsedDate && !isNaN(parsedDate.getTime())
            ? parsedDate.toISOString()
            : '';

        seenLinks.add(link);
        collected.push({
          title,
          link,
          source: feed.name,
          publishedAt: isoDate,
        });
      }
    } catch (err) {
      Logger.log(`Error fetching ${feed.name}: ${err}`);
    }
  }

  // Sort newest first.
  collected.sort((a, b) => {
    const tA = a.publishedAt ? new Date(a.publishedAt).getTime() : 0;
    const tB = b.publishedAt ? new Date(b.publishedAt).getTime() : 0;
    return tB - tA;
  });

  const top = collected.slice(0, MAX_ITEMS);
  const updatedAt = new Date().toISOString();

  sheet.clearContents();
  sheet.appendRow(['title', 'link', 'source', 'publishedAt', 'updatedAt']);

  if (top.length > 0) {
    const rows = top.map((item) => [
      item.title,
      item.link,
      item.source,
      item.publishedAt,
      updatedAt,
    ]);
    sheet.getRange(2, 1, rows.length, 5).setValues(rows);
  }

  Logger.log(`Saved ${top.length} dining news items at ${updatedAt}`);
}

/**
 * Web App endpoint routed by `?feed=dining` vs `?feed=jobs`.
 *
 * IMPORTANT: Because Apps Script only allows one `doGet(e)` per project, keep
 * only this single `doGet(e)` when both dining news and jobs live in the same
 * spreadsheet project. Rename your jobs script's `doGet` to `handleJobsGet_(e)`
 * (or adjust `JOBS_SHEET_NAME` below to match your jobs tab name).
 */
function doGet(e) {
  const feed = (e && e.parameter && e.parameter.feed || '').toLowerCase();

  if (feed === 'jobs') {
    if (typeof handleJobsGet_ === 'function') {
      return handleJobsGet_(e);
    }
    return jsonResponse_([]);
  }

  return getDiningNewsJson_();
}

function getDiningNewsJson_() {
  const ss = SpreadsheetApp.getActiveSpreadsheet();
  const sheet = ss.getSheetByName(DINING_SHEET_NAME);
  if (!sheet) {
    return jsonResponse_([]);
  }

  const values = sheet.getDataRange().getValues();
  if (values.length <= 1) {
    return jsonResponse_([]);
  }

  const items = [];
  for (let i = 1; i < values.length; i++) {
    const [title, link, source, publishedAt] = values[i];
    if (!title || !link) continue;
    items.push({
      title: String(title).trim(),
      link: String(link).trim(),
      source: String(source || '').trim(),
      publishedAt:
        publishedAt instanceof Date
          ? publishedAt.toISOString()
          : String(publishedAt || '').trim(),
    });
  }

  return jsonResponse_(items);
}

/**
 * Run once to schedule `refreshDiningNews` every 60 minutes.
 */
function installHourlyTrigger() {
  const triggers = ScriptApp.getProjectTriggers();
  for (const trigger of triggers) {
    if (trigger.getHandlerFunction() === 'refreshDiningNews') {
      ScriptApp.deleteTrigger(trigger);
    }
  }

  ScriptApp.newTrigger('refreshDiningNews').timeBased().everyHours(1).create();
  Logger.log('Installed hourly trigger for refreshDiningNews.');
}

function jsonResponse_(payload) {
  return ContentService.createTextOutput(JSON.stringify(payload)).setMimeType(
    ContentService.MimeType.JSON,
  );
}

function cleanText_(raw) {
  return raw
    .replace(/&#8217;|&#8216;/g, "'")
    .replace(/&#8220;|&#8221;/g, '"')
    .replace(/&#038;|&amp;/g, '&')
    .replace(/&nbsp;/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}
