// NOVA XTUNNEL - "live" reseller stats returned as JSON so the reseller dashboard (and the
// admin's reseller detail page) can refresh the consumed quota / online counters without a
// full page reload. Values are pre-formatted server-side with the same helpers the EJS views
// use, so the numbers shown after a refresh are identical to the ones rendered initially.

const quota = require('./quota');

function quotaLevel(pct) {
  if (pct >= 100) return 'quota-bar-danger';
  if (pct >= 80) return 'quota-bar-warning';
  return '';
}

function buildLiveStats(reseller, fmtData) {
  const stats = quota.getResellerStats(reseller);
  const totalQuota = reseller.data_quota_gb;

  return {
    online: `${stats.onlineClientCount} / ${reseller.max_users}`,
    consumed: `${fmtData(stats.consumedTotalGb)} / ${totalQuota == null ? '∞' : fmtData(totalQuota)}`,
    consumedPct: totalQuota ? Math.min(100, (stats.consumedTotalGb / totalQuota) * 100) : null,
    lockedClients: stats.lockedClientCount,
    expiredClients: stats.expiredClientCount,
    clients: stats.clients.map((c) => {
      const entry = {
        id: c.id,
        online: c.type === 'ssh' ? `${c._online || 0} / ${c.max_connections}` : null,
        used: c.usageGb != null ? fmtData(c.usageGb) : null,
        pct: null,
        level: ''
      };
      if (c.usageGb != null && c.quota_gb != null && c.quota_gb > 0) {
        entry.pct = Math.min(100, Math.round((c.usageGb / c.quota_gb) * 100));
        entry.level = quotaLevel(entry.pct);
      }
      return entry;
    }),
    updatedAt: new Date().toISOString()
  };
}

module.exports = { buildLiveStats };
