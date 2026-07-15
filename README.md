# IPConflictChecker

A PowerShell utility to monitor and detect IP address conflicts on a network by continuously checking for changes in the MAC address associated with a specific IP address using the ARP cache.

## Scripts
- `Check-IPConflict.ps1`: Script to monitor an IP address for conflicts. It pings the IP address continuously and checks the ARP table to see if the MAC address associated with it changes.
- `Check-IPConflict-Admin.ps1`: Alternative version of the script.

## Usage
Run the script and provide the target IP address when prompted, or pass it as an argument:
```powershell
.\Check-IPConflict.ps1 -TargetIP "192.168.1.100"
```

The script will run for a predefined duration (default 10 minutes) and check the ARP cache at regular intervals. If the MAC address associated with the IP changes, it will flag an IP conflict.
