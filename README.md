# nyc-taxi-driver-optimizer
R Shiny app that recommends optimal NYC taxi zones by hour using 2024–2025 TLC trip data, balancing demand, earning efficiency, driver safety, and personal constraints.
👉 [Launch the App](https://qk8144-ellie-feng.shinyapps.io/sarah-smartshift/)

<img width="1425" height="662" alt="Screenshot 2026-05-20 at 5 06 03 PM" src="https://github.com/user-attachments/assets/dd7f3cfc-70cf-4582-93c0-b9140d79a018" />

# 📌 Project Overview
This app was built to help NYC taxi drivers make smarter decisions about where to pick up passengers at any given time of day and day of week. Rather than relying on intuition, the app analyses over a year of real NYC TLC trip data to surface zones that offer the best combination of passenger demand and earning efficiency.
The app was designed around a persona — Sarah, a taxi driver navigating real-world constraints including family responsibilities, New York taxi regulations, and personal safety — to ensure the recommendations are practical, not just data-driven.

# 🎯 The Problem
NYC has 263 taxi zones. At any given hour, some zones are packed with passengers and yield strong earnings — others are quiet and inefficient. A driver who makes the wrong call can waste 30–60 minutes repositioning with no fare. This app removes that guesswork.

# 👩 Meet Sarah — Our Driver Persona
Sarah is a NYC yellow taxi driver with the following real-world constraints built into the app:
| Constraint | Detail |
| -------- | -------- |
| School pickup| Monday–Wednesday: must be in Manhattan by 3:00 PM to pick up her child |
| Safety | Avoids high-crime zones after 8:00 PM |
| Work hours | Based on NYC Taxi & Limousine Commission (TLC) legal shift limits |
| Days off | Does not work Sundays |

These constraints are not just cosmetic — they directly filter and weight the zone recommendations the app produces.
