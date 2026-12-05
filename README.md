# NYC Taxi Shift Planner: where should a driver wait for the next fare?

An R Shiny app that tells a New York yellow-cab driver which zones to head to right now, based on 2024–2025 NYC TLC trip records and the driver's own constraints (school pickup, safety at night, legal shift hours).

**[Open the live app](https://qk8144-ellie-feng.shinyapps.io/sarah-smartshift/)**

<img width="1417" alt="App screenshot: zone map with top 3 recommended zones" src="https://github.com/user-attachments/assets/70e87679-b708-4ed9-a12b-739135ab2fcb" />

## The business question

NYC has 263 taxi zones. At any hour, a few of them have plenty of passengers *and* pay well per hour of driving. Most don't. A driver who guesses wrong spends unpaid time cruising or repositioning. The question was:

> For a specific driver with real-life constraints, which zones give the best mix of demand and earnings at each hour of the week?

The user is a persona, Sarah. She drives Monday to Saturday, has to be in Manhattan by 3 PM on Monday to Wednesday for school pickup, and avoids high-crime areas after 8 PM.

## My role

This was a group assignment in the Master of Business Analytics at Melbourne Business School (2026). I came up with the app concept and built the data pipeline, the zone scoring method and the full Shiny app. My teammates helped with background research at the start.

## Approach

1. **Cleaning** ([01_data_cleaning](notebooks/01_data_cleaning.ipynb)). I removed impossible trips (drop-off before pickup, zero distance, no passengers, trips over 10 hours, average speed over 100 mph) and kept fare + tip as driver revenue.
2. **Exploring demand** ([02_demand_exploration](notebooks/02_demand_exploration.ipynb)). I looked at trips and earnings by weekday segment, hour and zone, for both pickups and drop-offs.
3. **Applying Sarah's schedule** ([03_zone_scoring](notebooks/03_zone_scoring.ipynb)). I kept only trips inside her working hours. On Monday to Wednesday, I also kept only trips that end in time for the 3 PM pickup.
4. **Scoring each zone, hour by hour.** For every zone × weekday × hour, I calculated trip count (demand) and average revenue per hour (efficiency), then ranked each zone against all the others *for that same hour*.
5. **A simple 2×2 rule the driver can read at a glance.** A zone counts as high on a measure if it's in the top 25% for that hour.

   | | High earnings per hour | Low earnings per hour |
   |---|---|---|
   | **High demand** | Green: go here first | Orange: busy, but lower pay |
   | **Low demand** | Yellow: pays well, but quieter | Red: avoid |

6. **App.** The app shows the colour map for the chosen day and hour, finds the driver's location and suggests the 3 best zones nearby. It switches to Manhattan-only after 2 PM on Monday to Wednesday and marks high-crime zones after 8 PM.

## Results

The final zone-hour table covers 259 zones and about 37 million trips.

- **Good spots are rare.** Only about 6% of zone-hour slots are Green, so a driver who picks zones by feel will usually be somewhere that is busy *or* well paid, but not both.
- **The airports dominate, and Manhattan provides the volume.** JFK, LaGuardia and nearby East Elmhurst are Green in more hour slots than any other zone. Overall, 75% of Green slots are in Manhattan and 22% in Queens.
- **Demand peaks on Thursday and Friday from 5 to 7 PM.** That's the strongest stretch of Sarah's week, and it falls in the hours she is free to drive.
- **Earnings impact.** A simulation in R (presented in our final pitch) projected that following the app's recommendations adds **$38–$72 per 10-hour shift** for a driver.

![Top zones](images/top_green_zones.png)

![Demand by day and hour](images/demand_heatmap.png)

## What a driver (or a fleet manager) should do with this

- Start Thursday and Friday evening shifts near the airports or Midtown, not in outer-borough residential zones.
- On school days, work Manhattan zones after 2 PM, so the last fare ends close to the pickup point.
- A fleet or ride-hail operator could use the same zone-hour scoring to steer idle drivers, or to set incentives for under-served hours.

## What was hard

- **Revenue per hour breaks down on very short trips.** A 10-second trip with a minimum fare works out to thousands of dollars an hour, and the largest value in the table is $96,000 an hour. Ranking zones within each hour limits how far one bad record can move the map, but a few small zones still look better than they really are.
- **Turning a person's day into data rules.** "Be at school by 3 PM" became a filter on drop-off time *and* drop-off borough, not just on pickup time.
- **Size.** The raw files have tens of millions of rows, so I saved cleaned data to Parquet between steps instead of reloading the CSVs.

## What I'd improve next

- Drop trips under 2 minutes and use the median rather than the mean for revenue per hour.
- Count the unpaid time to drive to a recommended zone, not only the fare once you're there.
- Backtest the recommendations on a month the model has not seen, against a "stay where you are" baseline.
- Subtract fuel and tolls, so the score reflects profit rather than revenue.

## Tools

Python (pandas, GeoPandas) for cleaning and aggregation · R Shiny, Leaflet and sf for the app · Parquet for intermediate data.

## Run it yourself

```r
# in R, from the repo root
install.packages(c("shiny", "shinyjs", "dplyr", "leaflet", "sf", "DT", "scales"))
shiny::runApp("app")
```

The app reads the pre-computed `app/taxi_zone_hour_analysis.csv` and the zone shapefile in `app/taxi_zones/`. To rebuild the table from scratch, download the Yellow Taxi Parquet files from the [NYC TLC Trip Record Data page](https://www.nyc.gov/site/tlc/about/tlc-trip-record-data.page) into `data/raw/` and run the notebooks in order. The raw files are not stored in this repo because of their size.

```
app/          Shiny app, zone-hour table, taxi zone shapefile
notebooks/    01 cleaning → 02 demand exploration → 03 zone scoring
scripts/      script that draws the README charts
images/       README charts
```

Data: NYC Taxi & Limousine Commission trip records and taxi zone shapefile (public).
