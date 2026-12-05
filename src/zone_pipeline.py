"""Rebuild the zone-hour table from raw NYC TLC yellow-taxi files, and backtest it.

Usage (from the repo root):
    python src/zone_pipeline.py build    data/raw/train/*.parquet
    python src/zone_pipeline.py backtest data/raw/holdout/*.parquet

`build` writes app/taxi_zone_hour_analysis.csv (the table the Shiny app reads).
`backtest` scores trips from months the table has never seen and writes
output/backtest_*.csv.
"""
import sys
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
ZONES = ROOT / "data" / "taxi_zone_lookup.csv"
TABLE = ROOT / "app" / "taxi_zone_hour_analysis.csv"
OUT = ROOT / "output"

MIN_TRIP_MIN = 2      # trips shorter than this make "revenue per hour" explode
MIN_SLOT_TRIPS = 30   # a zone-hour needs this many trips before its earnings rate is trusted
TOP = 0.75            # top 25% within the same day and hour counts as "high"
COLS = ["tpep_pickup_datetime", "tpep_dropoff_datetime", "passenger_count",
        "trip_distance", "PULocationID", "DOLocationID", "fare_amount",
        "tip_amount", "total_amount"]


def load_clean(files):
    """Read raw monthly files and apply the cleaning rules."""
    parts = []
    for f in files:
        part = pd.read_parquet(f, columns=COLS)
        # each monthly file contains a few stray timestamps from other months
        month = part["tpep_pickup_datetime"].dt.to_period("M").mode()[0]
        parts.append(part[part["tpep_pickup_datetime"].dt.to_period("M") == month])
    df = pd.concat(parts, ignore_index=True)
    n0 = len(df)
    df["duration_min"] = (df["tpep_dropoff_datetime"] - df["tpep_pickup_datetime"]).dt.total_seconds() / 60
    df = df[(df["duration_min"] >= MIN_TRIP_MIN) & (df["duration_min"] < 600)
            & (df["trip_distance"] > 0) & (df["trip_distance"] < 200)
            & (df["passenger_count"] >= 1) & (df["total_amount"] > 0)]
    speed = df["trip_distance"] / (df["duration_min"] / 60)
    df = df[(speed > 0) & (speed < 100)].copy()
    df["revenue"] = df["fare_amount"] + df["tip_amount"]
    df["hours"] = df["duration_min"] / 60
    zones = pd.read_csv(ZONES)
    lookup = zones.set_index("LocationID")
    df["PU_Zone"] = df["PULocationID"].map(lookup["Zone"])
    df["PU_Borough"] = df["PULocationID"].map(lookup["Borough"])
    df["DO_Borough"] = df["DOLocationID"].map(lookup["Borough"])
    df = df.dropna(subset=["PU_Zone"])
    print(f"cleaning kept {len(df):,} of {n0:,} trips ({len(df) / n0:.0%})")
    return df


def sarah_filter(df):
    """Keep trips inside Sarah's working hours and school-run constraint."""
    pu, do = df["tpep_pickup_datetime"], df["tpep_dropoff_datetime"]
    day, h, m = pu.dt.day_name(), pu.dt.hour, pu.dt.minute
    drop_h = do.dt.hour + do.dt.minute / 60
    mon_wed = day.isin(["Monday", "Tuesday", "Wednesday"])
    work = (
        (day == "Saturday")
        | (day.isin(["Thursday", "Friday"]) & h.between(5, 22))
        | (mon_wed & (((h == 8) & (m >= 10)) | h.between(9, 13) | ((h == 14) & (m <= 50))))
    )
    school_ok = ~mon_wed | (drop_h < 14) | ((drop_h < 14.5) & (df["DO_Borough"] == "Manhattan"))
    out = df[work & school_ok].copy()
    out["pickup_day_name"], out["pickup_hour"] = day[out.index], h[out.index]
    return out


def zone_hour_table(df):
    """Demand and earnings rate per zone x weekday x hour, with the 2x2 colour rule.

    Earnings rate = total fare+tip / total hours driven with a passenger
    (a ratio of sums, so one very short trip can't dominate).
    """
    keys = ["PU_Zone", "PU_Borough", "pickup_day_name", "pickup_hour"]
    t = df.groupby(keys).agg(trip_count=("revenue", "size"), revenue=("revenue", "sum"),
                             hours=("hours", "sum")).reset_index()
    t["avg_efficiency"] = t["revenue"] / t["hours"]
    t["avg_duration"] = t["hours"] / t["trip_count"]
    g = t.groupby(["pickup_day_name", "pickup_hour"])
    t["trip_count_percentile"] = g["trip_count"].rank(pct=True)
    reliable = t["trip_count"] >= MIN_SLOT_TRIPS
    t["efficiency_percentile"] = (t["avg_efficiency"].where(reliable)
                                  .groupby([t["pickup_day_name"], t["pickup_hour"]]).rank(pct=True))
    hi_d = t["trip_count_percentile"] >= TOP
    hi_e = t["efficiency_percentile"].fillna(0) >= TOP
    t["zone_color"] = np.select([hi_d & hi_e, hi_d, hi_e], ["green", "orange", "yellow"], "red")
    t["efficiency_percentile"] = t["efficiency_percentile"].fillna(0)
    return t.drop(columns=["revenue", "hours"])


def backtest(df, table):
    """Earnings rate on unseen months, by the colour the table gave each zone-hour."""
    keys = ["PU_Zone", "pickup_day_name", "pickup_hour"]
    m = df.merge(table[keys + ["zone_color"]], on=keys, how="left")
    m["zone_color"] = m["zone_color"].fillna("not rated")
    by_colour = m.groupby("zone_color").agg(trips=("revenue", "size"), revenue=("revenue", "sum"),
                                            hours=("hours", "sum"))
    by_colour["earnings_per_driving_hour"] = by_colour["revenue"] / by_colour["hours"]
    by_colour["share_of_trips"] = by_colour["trips"] / by_colour["trips"].sum()
    # same comparison inside each weekday-hour, so Green isn't just "busier hours"
    slot = m.groupby(["pickup_day_name", "pickup_hour"]).agg(all_rev=("revenue", "sum"), all_hrs=("hours", "sum"))
    green = (m[m["zone_color"] == "green"].groupby(["pickup_day_name", "pickup_hour"])
             .agg(g_rev=("revenue", "sum"), g_hrs=("hours", "sum"), g_trips=("revenue", "size")))
    s = slot.join(green, how="inner")
    s["all_rate"], s["green_rate"] = s["all_rev"] / s["all_hrs"], s["g_rev"] / s["g_hrs"]
    s["uplift"] = s["green_rate"] / s["all_rate"] - 1
    return by_colour.drop(columns=["revenue", "hours"]), s.reset_index()


if __name__ == "__main__":
    mode, files = sys.argv[1], sys.argv[2:]
    trips = sarah_filter(load_clean(files))
    OUT.mkdir(exist_ok=True)
    if mode == "build":
        table = zone_hour_table(trips)
        table.to_csv(TABLE, index=False)
        print(f"wrote {TABLE} ({len(table):,} zone-hours, {table['trip_count'].sum():,} trips)")
    elif mode == "backtest":
        by_colour, by_slot = backtest(trips, pd.read_csv(TABLE))
        by_colour.to_csv(OUT / "backtest_by_colour.csv")
        by_slot.to_csv(OUT / "backtest_by_slot.csv", index=False)
        print(by_colour.round(3))
        print(f"median uplift of Green vs all zones in the same hour: {by_slot['uplift'].median():+.1%}")
