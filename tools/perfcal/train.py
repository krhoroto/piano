"""Train the performance model on the (n)ASAP consensus targets (dataset.py) and report how well it
predicts pianists' shaping in pieces it has never seen (cross-validation by piece).

Usage: train.py <train.npz> <model out dir>
"""
import os, sys, json
import numpy as np
from sklearn.ensemble import HistGradientBoostingRegressor
from sklearn.model_selection import GroupKFold
import joblib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from features import GROUP_FEATURES, NOTE_FEATURES

TARGETS = {"yt": ("Xg", "wg", "sg"), "yl": ("Xg", "wg", "sg"), "yv": ("Xn", "wn", "sn"), "ya": ("Xn", "wn", "sn")}
PARAMS = dict(max_iter=400, learning_rate=0.05, max_leaf_nodes=31, min_samples_leaf=80, l2_regularization=1.0)


def corr(a, b):
    return float(np.corrcoef(a, b)[0, 1])


def main():
    D = np.load(sys.argv[1]); out = sys.argv[2]
    os.makedirs(out, exist_ok=True)
    report = {}
    for t, (xk, wk, sk) in TARGETS.items():
        X, y, w, s = D[xk], D[t], D[wk], D[sk]
        ok = np.isfinite(y) & (w > 0)
        X, y, w, s = X[ok], y[ok], w[ok], s[ok]
        pred = np.zeros_like(y)
        for tr, te in GroupKFold(5).split(X, y, s):
            m = HistGradientBoostingRegressor(**PARAMS).fit(X[tr], y[tr], sample_weight=w[tr])
            pred[te] = m.predict(X[te])
        r = corr(pred, y)
        # per piece, then the median: how much of each unseen piece's shape the model gets
        per = []
        for name in np.unique(s):
            k = s == name
            if k.sum() > 100 and np.std(y[k]) > 0: per.append(corr(pred[k], y[k]))
        gain = float(np.std(y) / max(1e-9, np.std(pred)))
        report[t] = {"r_all": round(r, 3), "r_piece_median": round(float(np.median(per)), 3), "n": int(len(y)),
                     "sd_target": round(float(np.std(y)), 4), "sd_pred": round(float(np.std(pred)), 4), "gain": round(gain, 3)}
        print(t, report[t], flush=True)
        m = HistGradientBoostingRegressor(**PARAMS).fit(X, y, sample_weight=w)
        joblib.dump(m, os.path.join(out, f"{t}.joblib"), compress=3)
        np.savez_compressed(os.path.join(out, f"cv_{t}.npz"), pred=pred, y=y, s=s)
    report["features"] = {"group": GROUP_FEATURES, "note": NOTE_FEATURES}
    json.dump(report, open(os.path.join(out, "report.json"), "w"), indent=1)


if __name__ == "__main__":
    main()
