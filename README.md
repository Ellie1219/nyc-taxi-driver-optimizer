# Where should a taxi driver wait for the next fare?

**A shift-planning app for one NYC driver, built on 2 years of trip data and then tested on 7.8 million trips it had never seen.**

**[Open the live app](https://qk8144-ellie-feng.shinyapps.io/sarah-smartshift/)** · **[1-page memo (PDF)](docs/memo.pdf)** · R Shiny · Python · 37M trips (Nov 2023 – Nov 2025) · validated on Mar–Apr 2026

<img width="1417" alt="App: colour-coded zone map with the top 3 nearby zones" src="https://github.com/user-attachments/assets/70e87679-b708-4ed9-a12b-739135ab2fcb" />

## Results at a glance

- **The recommendations hold up on new data.** In March–April 2026, Green zones earned **$88 per paid hour, against $75 for the average trip in the same hour (+16%)**. They beat the same-hour average in **96% of weekday-hours**.
- **Distance decides whether it's worth it.** The advantage is about **$9 per paid hour** if the driver needs 2 minutes to get there, and it **disappears at about 8 minutes**. That's why the app only recommends zones within 5 km.
- **I found and fixed a flaw in the original earnings metric.** It let a handful of very short trips push quiet zones to the top, and "Yellow" zones under-performed when tested. With the fixed metric, Green picks pay **+17.8%** over the same-hour average (up from +11.0%), and Yellow zones now do what the colour guide promises.

## The problem

Sarah drives a yellow cab in New York. She has to be in Manhattan for school pickup at 3 PM on Monday to Wednesday, she avoids high-crime areas after 8 PM, and she works within the TLC's legal hours. NYC has 263 taxi zones. At any hour only a few have both plenty of passengers *and* good pay per hour, and a wrong guess means unpaid time spent cruising.

> **Decision to support:** *Right now, given where I am and what I have to do today, which zone should I drive to?*

## What the data shows

### 1. Demand is concentrated in time as well as place
Thursday and Friday evenings (5–7 PM) are the busiest hours Sarah is allowed to drive, and Saturday demand stays high from late morning to midnight. On school days, her window (8:10 AM – 2:50 PM) is steady but never peaks.

![Demand by day and hour](images/demand_heatmap.png)

**So what:** Thursday–Saturday is where extra hours pay off most. Monday to Wednesday is about staying efficient close to Manhattan.

### 2. Good spots are rare, and mostly airports and Lower/Midtown Manhattan
Only about **6% of zone-hours** are Green: top 25% for demand *and* for earnings per hour, compared with every other zone in the same hour. JFK, LaGuardia and East Elmhurst lead, followed by Times Square, the Financial District and the World Trade Center area. Three-quarters of Green slots are in Manhattan.

![Top zones](images/top_green_zones.png)

**So what:** a driver choosing by feel will usually be somewhere busy *or* well paid, but not both. That gap is what the app closes.

### 3. Tested on months it had never seen, the map still works
I matched every March–April 2026 trip inside Sarah's hours to the colour the map gave its zone and hour.

![Backtest by colour](images/backtest_by_colour.png)

Green paid the most and Red the least, as designed. **Yellow ("high pay, low demand") did not:** it paid less than Orange. That pointed to a problem in how earnings were measured.

### 4. The fix: measure earnings the way a driver experiences them
The original metric averaged each trip's own revenue per hour. A 30-second trip with a minimum fare works out to hundreds of dollars an hour (the largest value in the table is $96,000 an hour), so a few odd trips could make a quiet zone look lucrative. The fixed metric:

- drops trips under 2 minutes;
- uses **total fares ÷ total hours driven** for each zone-hour, so one trip can't dominate;
- only rates a zone's earnings once it has at least 30 trips in that hour.

I built both versions on March 2026 and tested them on April 2026:

![Metric fix](images/metric_fix.png)

| | Original metric | Fixed metric |
|---|---|---|
| Green zones, $ per paid hour | $81.85 | **$87.62** |
| Yellow zones, $ per paid hour | $79.70 | **$90.24** |
| Green share of trips | 50% | 25% |
| Green uplift vs same-hour average (median) | +11.0% | **+17.8%** |

**So what:** the fixed map is more selective and more valuable, and every colour now means what it says.

### 5. What it's worth after the drive there

| Repositioning per hour | Green zones | All zones, same hours | Difference |
|---|---|---|---|
| 0 min | $87.68 | $75.37 | +$12.31 |
| 2 min | $84.76 | $75.37 | **+$9.38** |
| 8 min | $75.99 | $75.37 | +$0.62 |

Figures are per hour with a passenger in March–April 2026.

## Recommendations

**For Sarah:**
- Work Thursday and Friday evenings and Saturday daytime near the airports or Midtown and Lower Manhattan.
- Only reposition to a Green zone if it's **under about 5 minutes away**. Beyond about 8 minutes, staying put pays the same.
- On school days after 2 PM, take Manhattan-only fares so the last drop-off ends near school.

**For the next version of the app:**
- Rebuild the zone table with the fixed metric (`src/zone_pipeline.py build`).
- Rank nearby zones by **drive time**, not straight-line distance, since the benefit depends on minutes rather than kilometres.

**For a fleet or ride-hail operator:** the same zone-hour scoring can steer idle drivers, or set incentives in hours where demand is high but supply is thin.

## Key decisions and trade-offs

- **Rank within each hour, not across the week.** A zone is judged only against other zones *at the same time*, so recommendations reflect where to be *now*.
- **A simple 2×2 rule instead of a predictive model.** A driver glancing at a phone needs a colour, not a probability. The backtest shows the simple rule is enough to find better zones.
- **Like-for-like validation.** Our final presentation estimated $38–72 more per day by comparing the app's earnings rate with an average NYC taxi-driver wage. That compares gross fares with take-home pay, so I replaced it with the same-hour backtest above, using the same measure on both sides.

## Limitations and next steps

- The data shows time *with* a passenger, not time spent waiting for one, so the results are per paid hour, not per shift.
- Repositioning is modelled as a flat number of minutes. Real drive times from a routing API would make the distance rule exact.
- Safety zones come from published neighbourhood crime rankings, not trip data.
- Next: rebuild the app on the fixed metric using the full 24 months, and add drive-time ranking.

## How it's built

```
NYC TLC trip records ─▶ clean (bad timestamps, zero distance, speeds > 100 mph, trips < 2 min)
                     ─▶ Sarah's rules (legal hours, school run, no Sundays)
                     ─▶ zone × weekday × hour table (demand, earnings rate, 2×2 colour)
                     ─▶ R Shiny app (map, top-3 nearby zones, safety and school modes)
                     ─▶ backtest on unseen months
```

| Path | What's in it |
|---|---|
| `app/` | Shiny app, the zone-hour table it reads, taxi zone shapefile |
| `notebooks/01_data_cleaning` | Cleaning rules and checks on the raw trip files |
| `notebooks/02_demand_exploration` | Demand and earnings by weekday, hour and zone |
| `notebooks/03_zone_scoring` | Sarah's schedule filter and the original zone scoring |
| `notebooks/04_validation_and_metric_fix` | Backtest on Mar–Apr 2026, metric diagnosis and fix, repositioning check |
| `src/zone_pipeline.py` | Reusable pipeline: `build` the table from raw files, `backtest` it on new months |
| `docs/memo.pdf` | One-page memo with findings and recommendations |
| `data/` | Zone lookup; raw TLC files go in `data/raw/` (not stored in the repo) |

## Run it

```r
# the app (from the repo root, in R)
install.packages(c("shiny", "shinyjs", "dplyr", "leaflet", "sf", "DT", "scales"))
shiny::runApp("app")
```

```bash
# rebuild or test the zone table (Python)
pip install pandas pyarrow
python src/zone_pipeline.py build    data/raw/train/*.parquet
python src/zone_pipeline.py backtest data/raw/holdout/*.parquet
```

Raw monthly files: [NYC TLC Trip Record Data](https://www.nyc.gov/site/tlc/about/tlc-trip-record-data.page) (Yellow Taxi, Parquet).

---

*Group project, Master of Business Analytics, Melbourne Business School (2026). I designed and built the data pipeline, zone scoring and Shiny app; teammates contributed early background research. The 2026 validation and metric fix were added afterwards.*
