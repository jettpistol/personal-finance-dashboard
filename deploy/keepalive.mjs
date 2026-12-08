// Holds a fixed block of memory so Oracle Cloud doesn't treat an Always Free Ampere A1
// server as idle. Oracle reclaims an Always Free instance when, over 7 days, CPU (95th
// percentile), network AND memory are all below 20% (memory applies to A1 shapes only).
// Keeping memory above 20% is enough to break that rule without burning CPU.
// See docs/deploy/oracle-cloud.md. Only started with: docker compose --profile oracle up -d
const mb = Number(process.env.KEEPALIVE_MB || 1200);
if (!Number.isFinite(mb) || mb <= 0) {
  console.error(`keepalive: KEEPALIVE_MB must be a positive number, got "${process.env.KEEPALIVE_MB}"`);
  process.exit(1);
}

const PAGE = 4096;
const block = Buffer.allocUnsafe(mb * 1024 * 1024);
// Write every page so the memory is really in use (resident), not only reserved.
block.fill(1);
console.log(`keepalive: holding ${mb} MB`);

// Touch every page once an hour so the kernel keeps treating it as active memory.
setInterval(() => {
  for (let i = 0; i < block.length; i += PAGE) block[i] ^= 1;
}, 60 * 60_000);

process.on('SIGTERM', () => process.exit(0));
process.on('SIGINT', () => process.exit(0));
