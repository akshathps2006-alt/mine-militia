# Free online server on Oracle Cloud (step by step)

Oracle's menus change names sometimes; the idea stays the same.

1. **Sign up** at oracle.com/cloud/free. Pick the home region closest to your players
   (cannot be changed later). A card is used only to verify you; stay on "Always Free" resources.
2. **Create the VM**: menu -> Compute -> Instances -> Create instance.
   - Image: **Ubuntu 22.04 or 24.04**
   - Shape: Ampere (ARM) `VM.Standard.A1.Flex` with 2 OCPU / 12 GB, or the small AMD `VM.Standard.E2.1.Micro`
     (look for the "Always Free-eligible" label). If ARM says "out of capacity", try again later or use AMD.
   - Networking: keep "Assign a public IPv4 address" ON.
   - Under SSH keys: **Generate a key pair** and download the private key (.key file).
3. **Open the ports**: open the instance -> its Subnet -> Default Security List -> Add Ingress Rules:
   - Source CIDR `0.0.0.0/0`, protocol **TCP**, destination port **8080**
   - Source CIDR `0.0.0.0/0`, protocol **UDP**, destination port range **9000-9099**
4. **Connect**: easiest is the instance page -> Cloud Shell / "Connect" (no tools needed), or from a PC:
   `ssh -i yourkey.key ubuntu@PUBLIC_IP`
5. **Run the setup** (copy-paste, about 3 minutes):
   `curl -fsSL https://raw.githubusercontent.com/akshathps2006-alt/mine-militia/v4-rebuild/server/setup_server.sh | bash`
   It prints `Server is running ... YOUR_IP:8080`.
6. **Test**: open `http://PUBLIC_IP:8080/health` in a browser. If it shows ok, players can join.
7. In the app: ONLINE PLAY -> type `PUBLIC_IP:8080` (or send the IP to the developer to bake it in).

Update after a new release: run step 5 again, then install the new APK (server and app must match).
Logs: `sudo journalctl -u mine-militia -f`
