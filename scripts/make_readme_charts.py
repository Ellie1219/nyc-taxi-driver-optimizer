import sys, pandas as pd, matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import LinearSegmentedColormap
src = sys.argv[1] if len(sys.argv) > 1 else "app/taxi_zone_hour_analysis.csv"
out = sys.argv[2] if len(sys.argv) > 2 else "images"
d = pd.read_csv(src)
TXT, TXT2 = "#191919", "#666666"
plt.rcParams.update({"font.size": 10, "text.color": TXT, "axes.labelcolor": TXT2,
                     "xtick.color": TXT2, "ytick.color": TXT2, "axes.edgecolor": "#cccccc"})
# 1. green slots by zone (top 10)
g = d[d.zone_color == "green"].groupby(["PU_Zone", "PU_Borough"]).size().sort_values().tail(10)
fig, ax = plt.subplots(figsize=(8, 4.6))
labels = [f"{z} ({b})" for z, b in g.index]
ax.barh(labels, g.values, color="#257de0", height=0.6)
for y, v in enumerate(g.values):
    ax.text(v + 1, y, str(v), va="center", color=TXT2, fontsize=9)
ax.set_xlabel("Hour slots rated 'Green' (high demand + high earnings per hour)")
ax.set_title("Zones that are most often a top pick during Sarah's working hours", loc="left", fontsize=12)
for s in ["top", "right"]: ax.spines[s].set_visible(False)
ax.grid(axis="x", color="#eeeeee"); ax.set_axisbelow(True)
fig.tight_layout(); fig.savefig(f"{out}/top_green_zones.png", dpi=160)
# 2. demand heatmap day x hour
days = ["Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"]
p = d.pivot_table(index="pickup_day_name", columns="pickup_hour", values="trip_count", aggfunc="sum").reindex(days)
p = p / 1e3
cmap = LinearSegmentedColormap.from_list("blue", ["#cce3fd","#84b9f3","#338ced","#1b64be","#0e3d7e"])
cmap.set_bad("#f5f5f5")
fig, ax = plt.subplots(figsize=(9, 3.4))
im = ax.imshow(p.values, aspect="auto", cmap=cmap)
ax.set_yticks(range(len(days)), [x[:3] for x in days]); ax.set_xticks(range(24), range(24))
ax.set_xlabel("Pickup hour (grey = outside Sarah's working hours)")
ax.set_title("Taxi trips in Sarah's working hours, by day and hour (thousands)", loc="left", fontsize=12)
cb = fig.colorbar(im, ax=ax, fraction=0.025); cb.outline.set_visible(False)
for s in ax.spines.values(): s.set_visible(False)
fig.tight_layout(); fig.savefig(f"{out}/demand_heatmap.png", dpi=160)
