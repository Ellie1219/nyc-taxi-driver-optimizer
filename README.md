# nyc-taxi-driver-optimizer
R Shiny app that recommends optimal NYC taxi zones by hour using 2024–2025 TLC trip data, balancing demand, earning efficiency, driver safety, and personal constraints.
👉 [Launch the App](https://qk8144-ellie-feng.shinyapps.io/sarah-smartshift/)

<img width="1425" height="662" alt="Screenshot 2026-05-20 at 5 06 03 PM" src="https://github.com/user-attachments/assets/dd7f3cfc-70cf-4582-93c0-b9140d79a018" />

## 📌 Project Overview
This app was built to help NYC taxi drivers make smarter decisions about where to pick up passengers at any given time of day and day of week. Rather than relying on intuition, the app analyses over a year of real NYC TLC trip data to surface zones that offer the best combination of passenger demand and earning efficiency.
The app was designed around a persona — Sarah, a taxi driver navigating real-world constraints including family responsibilities, New York taxi regulations, and personal safety — to ensure the recommendations are practical, not just data-driven.

## 🎯 The Problem
NYC has 263 taxi zones. At any given hour, some zones are packed with passengers and yield strong earnings — others are quiet and inefficient. A driver who makes the wrong call can waste 30–60 minutes repositioning with no fare. This app removes that guesswork.

## 👩 Meet Sarah — Our Driver Persona
Sarah is a NYC yellow taxi driver with the following real-world constraints built into the app:
| Constraint | Detail |
| -------- | -------- |
| School pickup| Monday–Wednesday: must be in Manhattan by 3:00 PM to pick up her child |
| Safety | Avoids high-crime zones after 8:00 PM |
| Work hours | Based on NYC Taxi & Limousine Commission (TLC) legal shift limits |
| Days off | Does not work Sundays |

These constraints are not just cosmetic — they directly filter and weight the zone recommendations the app produces.

## 📊 Data Source
Source: [NYC Taxi & Limousine Commission (TLC) Trip Record Data](https://www.nyc.gov/site/tlc/about/tlc-trip-record-data.page)
Coverage: 2024–2025 Yellow Taxi trip records
Key fields used: pickup datetime, pickup/dropoff location ID, fare amount, tip amount, trip duration
Zone mapping: NYC TLC taxi zone shapefiles (263 zones mapped to borough)

## ⚙️ Methodology
**Step 1 — Data Cleaning & Feature Engineering**
- Removed trips with zero or negative duration
- Computed driver_revenue = fare amount + tip amount
- Computed revenue_per_hour = driver revenue ÷ trip duration (hours)
- Extracted pickup hour, weekday, and zone from each record

**Step 2 — Sarah's Schedule Filter**
Trips outside Sarah's working hours were excluded before analysis:
| Day | Working Hours |
| -------- | -------- |
| Monday – Wednesday | 8:10 AM – 2:50 PM (must finish in time for school pickup) |
| Thursday – Friday | 5:00 AM – 10:00 PM |
| Saturday | Full day |
| Sunday | Not working |

For Monday–Wednesday, only trips completing before 2:00 PM (or before 2:30 PM if already in Manhattan) were included, ensuring Sarah is never stranded across town at pickup time.

**Step 3 — Zone-Hour Aggregation**
For every combination of zone × weekday × hour, we calculated:
- avg_efficiency: mean revenue per hour across all trips starting in that zone
- trip_count: total number of trips (proxy for passenger demand)
- avg_duration: mean trip duration in hours

**Step 4 — Percentile Ranking**
Within each weekday-hour slice, every zone was ranked by both metrics using percentile scoring:
- trip_count_percentile: where this zone ranks for demand vs all others at this time
- efficiency_percentile: where this zone ranks for earning rate vs all others at this time

**Step 5 — Zone Efficiency Matrix (2×2 Tier System)**
Zones in the top 25th percentile on a metric are classified as "high" for that dimension:
| | High Efficiency | Low Efficiency |
| --------| -------- | -------- |
| High Demand | 🟢 Green — Best zones (go here first) | 🟠 Orange — Busy but lower earnings |
| Low Demand | 🟡 Yellow — Efficient but quieter | 🔴 Red — Avoid if possible |
This framework mirrors the logic of a BCG Growth-Share Matrix — a familiar tool in business strategy — applied to real-time geospatial decision-making.

**Step 6 — Monday–Wednesday Afternoon Filtering**
After 2:00 PM on Mon/Wed/Thu, non-Manhattan zones are removed from the recommendation pool entirely, nudging Sarah back towards Manhattan for short-return trips before her 3:00 PM pickup.

## 📱 App Features & How to Use
### Step-by-Step Guide
**1. Select Date & Time**
Use the date and time pickers to set when Sarah wants to start driving. The app will load the zone tier map for that exact weekday and hour.
**2. Find My Location**
Click "Find My Location" — on first use, allow the browser to access your location. Sarah's current position appears as a blue dot on the map, surrounded by a transparent circle representing a 5 km radius.
**3. Read the Zone Colour Guide**
The map is colour-coded using the Zone Efficiency Matrix (see above). A legend is shown on-screen for quick reference.
**4. View Contextual Info** 
Based on the selected time and Sarah's location, the app displays:
- Distance from home and school
- Whether Sarah is in a school-pickup constrained window
- Whether safety restrictions are active
**5. Get Your Top 3 Recommendations**
The app highlights the **3 best zones** for Sarah to head to right now — chosen by combining tier classification, proximity to her current location, and her active constraints. Click on a recommended zone marker to see the distance and estimated earnings info.
⚠️ **After 8:00 PM — Safety Mode**
Zones classified as high-crime areas (based on NYC crime data) are shaded purple on the map as a warning. Sarah is advised to avoid these zones for personal safety.
📅 **Mon–Wed After 2:00 PM — Manhattan Mode**
The map automatically narrows to show only Manhattan zones, guiding Sarah to take short local trips so she can make the 3:00 PM school pickup without rushing across boroughs.
 
**Academic Context**
Built as a school project for the Master of Business Analytics program of Melbourne Business School, 2026.
The project simulates a real-world business analytics brief: given a rich operational dataset, design a decision-support tool that is practically useful for an end user with specific, human constraints — not just technically correct.
