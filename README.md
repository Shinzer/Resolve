# Resolve

Takes a wordlist of hostnames, resolves each via nslookup (optionally against a specific DNS server), then pings every resolved IP to check reachability.

# Usage:
```./resolve_and_ping.sh -f hostnames.txt [--dns-server x.x.x.x] [-o output_dir]```

# Outputs (in output_dir, default ./resolve_and_ping_results):
- resolved.txt     -> hostname,ip (only for names that resolved)
- unresolved.txt   -> hostnames that failed to resolve
- alive.txt        -> hostname,ip for hosts that responded to ping
- dead.txt         -> hostname,ip for hosts that did not respond
