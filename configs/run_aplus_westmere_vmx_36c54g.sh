#!/bin/bash
# WORK COPY (i1445): i1414 self-relative launcher + i1426 guard-adapt
#   + i1433 D1 (Phase 1 A) devirt/nested params: -cpu/-machine/31x -smbios/ide-hd
#   from i1433 drafts/run.sh.proposed (sha 0f59ad4f55ee4a2b175c41cc53386f076bf5583783102ff0351bec82b71f78ea).
set -Eeuo pipefail
umask 077
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
cd "$(dirname "$(readlink -f "$0")")"
[[ $PWD != /root/vfio541-native ]] || { echo "refusing to run from the original dir" >&2; exit 1; }
W=$PWD; B=/home/win11-vm; L=/var/lib/rayai/data/tasks/10/i585-ab
exec 8<"$L/window.lock" 9<"$L/measure.lock"
flock -n 8 && flock -n 9 || { echo 'VM maintenance lock busy'; exit 1; }
# i1426 guard-adapt (work copy only): Task 10 runs with paused=0; the owner
# explicitly opens a window by creating the copy-owned guard marker.
python3 "$W/window_guard.py" --marker "$W/GUARD_WINDOW_OPEN"
if pgrep -x qemu-system-x86 || pgrep -x swtpm || fuser /dev/vfio/46 "$B/win11.qcow2"; then echo 'VM or GPU busy'; exit 1; fi
[[ $(stat -c '%d:%i:%s:%Y:%Z' "$B/win11.qcow2") == "$(cat baseline/disk.stat)" ]] || { echo 'Base disk has changed, do not open this overlay'; exit 1; }
[[ $(df --output=avail -B1 . | tail -1) -gt 12884901888 ]]
[[ $(ls -1 /sys/kernel/iommu_groups/46/devices/ | wc -l) == 4 ]]
[[ -c /dev/vfio/46 && -c /dev/kvm && $(cat /sys/module/vfio/parameters/enable_unsafe_noiommu_mode) == N ]]
[[ -f vars.fd && -f system.qcow2 && -f tpm/tpm2-00.permall ]]
if ss -lntH | grep -Eq ':(5901|33389|45987)\b'; then echo 'Port busy'; exit 1; fi
for f in 0 1 2 3; do
  p=/sys/bus/pci/devices/0000:03:00.$f
  [[ $(basename "$(readlink -f "$p/driver")") == vfio-pci && $(basename "$(readlink -f "$p/iommu_group")") == 46 ]]
done
[[ $(cat /sys/bus/pci/devices/0000:03:00.0/device) == 0x2184 ]]
sha256sum -c --quiet baseline/original.sha256
for f in qmp.sock swtpm.sock qemu.pid; do [[ ! -e "$f" ]] || { echo "Inspect stale $f first"; exit 1; }; done
# i1814 P2: set -u early defaults for the QEMU_BIN guard below (same values as later assignment)
QEMU_BIN="${QEMU_BIN:-/var/lib/rayai/data/tasks/10/i1814/private/qemu-system-x86_64}"
QEMU_BIN_SHA256="${QEMU_BIN_SHA256:-1007a4169a062f8446aa4b2a8787cbdacc3edc3319220ef3baae75c05cd2dcc3}"
# i1815: QEMU_BIN fail-closed（占位未回填 / 缺失 / sha 不符 → 不启 swtpm/qemu）
[[ -x "$QEMU_BIN" && "$QEMU_BIN" != __PENDING_I1814_* ]] || { echo "QEMU_BIN placeholder/missing: $QEMU_BIN (待 i1814 fact 回填私有 QEMU 10.2.1 路径)" >&2; exit 1; }
[[ "$QEMU_BIN_SHA256" != __PENDING_I1814_* && "$QEMU_BIN_SHA256" =~ ^[0-9a-f]{64}$ ]] || { echo "QEMU_BIN_SHA256 placeholder/invalid: $QEMU_BIN_SHA256 (待 i1814 fact 回填)" >&2; exit 1; }
[[ "$(sha256sum "$QEMU_BIN" | awk '{print $1}')" == "$QEMU_BIN_SHA256" ]] || { echo "QEMU_BIN sha256 mismatch (-- i1814 fact)" >&2; exit 1; }
log="logs/$(date +%Y%m%d-%H%M%S)"
swtpm socket --tpm2 --tpmstate dir="$W/tpm" --ctrl type=unixio,path="$W/swtpm.sock",mode=0600 --terminate --log file="$W/$log-tpm.log" 8<&- 9<&- &
tp=$!
cleanup() {
  if kill -0 "$tp" 2>/dev/null; then kill -TERM "$tp" 2>/dev/null || :; fi
  wait "$tp" 2>/dev/null || :
  for f in swtpm.sock qmp.sock; do if [[ -S $f ]]; then rm -- "$f"; fi; done
}
trap cleanup EXIT
for t in {1..50}; do [[ -S swtpm.sock ]] && break; sleep .1; done
[[ -S swtpm.sock ]] && kill -0 "$tp" || exit 1
# ------------------------------------------------------------
# D1 统一身份（路线 A）: Broadwell-v2 / i7-5775C / Z97-A / DDR3-1600 / 2015 BIOS
#   年代链: i7-5775C (Broadwell-C, 2015-06, LGA1150/Z97, 4C/8T 3.3/3.7GHz)
#           + ASUS Z97-A + DDR3-1600 + 2015 BIOS（UEFI）
#   注意: model=61/stepping=2 与 Broadwell-v2 模型定义一致（QEMU 11.1.3 源
#         cpu.c:4398 与 10.2.1 -cpu help 同族），显式写出仅为自证。
#   flags 模板逐 token 依据见主报告 §2.1。
# ------------------------------------------------------------
CPU_MODEL="Westmere-v2"
CPU_MODEL_ID="Intel(R) Xeon(R) CPU           L5630  @ 2.13GHz"
SMBIOS_BLOB_DIR="$W/smbios_blobs"   # i1815 W1r2 A档: 26 blobs = 7 base + i1517 13 type8 (C2) + i1765 6 type18/20/26/27/28 (A1); 041/042 = i1786 Option A fixed (meih 0x1200)
SMBIOS_TYPE7_DIR="$W/smbios_type7"   # i2109: SMBIOS type7 cache blobs (Westmere-EP L5630: L1D 32K 8-way / L1I 32K 4-way / L2 256K 8-way / L3 12M 16-way); QEMU 10.2.1 has no type7 CLI/default builder
CPU_FEATURES="+rdtscp,+pdpe1gb,+pcid,+ss,+pbe,+tm,+ds,+acpi,-dtes64,-monitor,-ds-cpl,-smx,-est,-tm2,-xtpr,-pdcm,-dca,+vmx,-avx,-avx2,-fma,-f16c,-bmi1,-bmi2,-xsave,-fsgsbase,-smap,-smep,+x2apic,-invpcid,-rdseed,-adx,-rtm,-hle,-movbe,-rdrand,+tsc-deadline,+tsc-adjust,+spec-ctrl,+stibp,+ssbd,pmu=on"
MACHINE="pc-q35-10.2,accel=kvm,smm=on,vmport=off,x-oem-id=ALASKA,x-oem-table-id=A M I   "
# ------------------------------------------------------------
# i1815 W1 二期 A 档交接: 私有 QEMU 10.2.1 二进制（i1814 构建, 不 install / 不改 /usr/bin/qemu）
#   含 O-W1-2 P5 target/i386/cpu.c CPUID.6 ECX=1 + O-W1-4 P0..P4 6+1 补丁
#   （SPCR / thermalzone / WAET+FACP PM4+PNP pad+WSMT / SMBIOS C1+D3 merged / pci_vendor 0x1b36->0x8086）。
#   SMBIOS blob 优先时源 SMBIOS 段 inert；ACPI 段 + VEN_1B36 + CPUID.6 由本二进制生效。
#   PLACEHOLDER（待 i1814 fact 回填私有 QEMU 二进制绝对路径 + sha256；不得硬写 stock /usr/bin/qemu）。
# ------------------------------------------------------------
QEMU_BIN="${QEMU_BIN:-/var/lib/rayai/data/tasks/10/i1814/private/qemu-system-x86_64}"
QEMU_BIN_SHA256="${QEMU_BIN_SHA256:-1007a4169a062f8446aa4b2a8787cbdacc3edc3319220ef3baae75c05cd2dcc3}"

# ------------------------------------------------------------
# SMBIOS 全套（D1）— 逐字段可达性/缺口见 drafts/smbios_params_table.md
#   stock 10.2.1 缺口（CLI 不可达）:
#     type3 chassis (旧 x-chassis-type=3) -> stock 固定 0x01 Other
#     type7 Cache Information (旧 x-smbios-core/x-l3-size-kb) -> stock 无 CLI/无构建器
#     type16 ECC/max capacity (旧 x-smbios-core) -> stock 自动表 ECC=6
#     type17 memory_type DDR3/type_detail/width/voltage -> stock 默认 0x07/0x02/0xFFFF/0
#     type17 8G×2 -> 默认 smbios_memory_device_size=2TiB，-m 8G 只出 1 条 8G DIMM
#     FACP PM profile / ACPI creator(BXPC) -> Route B（QEMU 10.2.1 用户态补丁）
# ------------------------------------------------------------
SMBIOS_ARGS=(
  # i1979 candW_westmere2010: 2010-era 身份内联 SMBIOS（只读源自 staging/logs/argv_A0.log；41 条 >= gate smbios_count 31）
  -smbios "type=0,vendor=American Megatrends Inc.,version=0702,date=05/12/2011"
  -smbios "type=1,manufacturer=ASUSTeK Computer Inc.,product=Z8NA-D6,version=Rev 1.0x,serial=1208M0AA012345,uuid=5a0f7b52-6a4c-4f3e-9c81-2d3a7e6b4f10,sku=To be filled by O.E.M.,family=Server"
  -smbios "type=2,manufacturer=ASUSTeK Computer Inc.,product=Z8NA-D6,version=Rev 1.0x,serial=1208M0BB012345"
  -smbios "type=3,manufacturer=ASUSTeK Computer Inc.,version=Rev 1.0x,serial=1208M0CC012345,asset=To be filled by O.E.M.,sku=To be filled by O.E.M."
  -smbios "type=4,sock_pfx=CPU 0,manufacturer=Intel,version=$CPU_MODEL_ID,serial=,asset=To Be Filled By O.E.M.,part=To Be Filled By O.E.M.,processor-family=198"
  -smbios "type=17,loc_pfx=DIMM 0,bank=0,manufacturer=Samsung,serial=12345678,asset=To Be Filled By O.E.M.,part=M393B2G70BH0-YH9,speed=1333"
  -smbios "type=8,internal_reference=J1A1,external_reference=USB1,connector_type=18,port_type=16"
  -smbios "type=8,internal_reference=J2A1,external_reference=LAN1,connector_type=11,port_type=31"
  -smbios "type=9,slot_designation=PCI Slot 1,slot_type=165,slot_data_bus_width=13,current_usage=3,slot_length=4,slot_id=1,slot_characteristics1=12,slot_characteristics2=0"
  -smbios "type=41,designation=Onboard LAN 1,kind=ethernet,instance=1"
  -smbios "type=41,designation=Onboard LAN 2,kind=ethernet,instance=2"
  -smbios "type=41,designation=Onboard LAN 3,kind=ethernet,instance=3"
  -smbios "type=41,designation=Onboard LAN 4,kind=ethernet,instance=4"
  -smbios "type=41,designation=Onboard LAN 5,kind=ethernet,instance=5"
  -smbios "type=41,designation=Onboard LAN 6,kind=ethernet,instance=6"
  -smbios "type=41,designation=Onboard LAN 7,kind=ethernet,instance=7"
  -smbios "type=41,designation=Onboard LAN 8,kind=ethernet,instance=8"
  -smbios "type=41,designation=Onboard LAN 9,kind=ethernet,instance=9"
  -smbios "type=41,designation=Onboard LAN 10,kind=ethernet,instance=10"
  -smbios "type=41,designation=Onboard LAN 11,kind=ethernet,instance=11"
  -smbios "type=41,designation=Onboard LAN 12,kind=ethernet,instance=12"
  -smbios "type=41,designation=Onboard LAN 13,kind=ethernet,instance=13"
  -smbios "type=41,designation=Onboard LAN 14,kind=ethernet,instance=14"
  -smbios "type=41,designation=Onboard LAN 15,kind=ethernet,instance=15"
  -smbios "type=41,designation=Onboard LAN 16,kind=ethernet,instance=16"
  -smbios "type=41,designation=Onboard LAN 17,kind=ethernet,instance=17"
  -smbios "type=41,designation=Onboard LAN 18,kind=ethernet,instance=18"
  -smbios "type=41,designation=Onboard LAN 19,kind=ethernet,instance=19"
  -smbios "type=41,designation=Onboard LAN 20,kind=ethernet,instance=20"
  -smbios "type=41,designation=Onboard LAN 21,kind=ethernet,instance=21"
  -smbios "type=41,designation=Onboard LAN 22,kind=ethernet,instance=22"
  -smbios "type=41,designation=Onboard LAN 23,kind=ethernet,instance=23"
  -smbios "type=41,designation=Onboard LAN 24,kind=ethernet,instance=24"
  -smbios "type=41,designation=Onboard LAN 25,kind=ethernet,instance=25"
  -smbios "type=41,designation=Onboard LAN 26,kind=ethernet,instance=26"
  -smbios "type=41,designation=Onboard LAN 27,kind=ethernet,instance=27"
  -smbios "type=41,designation=Onboard LAN 28,kind=ethernet,instance=28"
  -smbios "type=41,designation=Onboard LAN 29,kind=ethernet,instance=29"
  -smbios "type=41,designation=Onboard LAN 30,kind=ethernet,instance=30"
  -smbios "type=41,designation=Onboard LAN 31,kind=ethernet,instance=31"
  -smbios "type=41,designation=Onboard LAN 32,kind=ethernet,instance=32"
  # i2109: SMBIOS type7 cache x4 (file= blobs; QEMU 10.2.1 has no type7 CLI builder)
  -smbios "file=$SMBIOS_TYPE7_DIR/007_type07_l1d_cache.bin"
  -smbios "file=$SMBIOS_TYPE7_DIR/008_type07_l1i_cache.bin"
  -smbios "file=$SMBIOS_TYPE7_DIR/009_type07_l2_cache.bin"
  -smbios "file=$SMBIOS_TYPE7_DIR/010_type07_l3_cache.bin"
)
args=(
  -name win11-vfio541 -machine "$MACHINE" -cpu "$CPU_MODEL,kvm=off,-hypervisor,model-id=Intel(R) Xeon(R) CPU           L5630  @ 2.13GHz,model=44,stepping=2,$CPU_FEATURES"
  -smp 36,sockets=1,cores=18,threads=2 -m 54G -nodefaults
  -drive if=pflash,unit=0,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd
  -drive if=pflash,unit=1,format=raw,file="$W/vars.fd"
  "${SMBIOS_ARGS[@]}"
  -drive if=none,id=hd0,file="$W/system.qcow2",format=qcow2,cache=writeback,discard=unmap
  -device "ide-hd,drive=hd0,bus=ide.0,bootindex=1,model=Samsung SSD 870 EVO 1TB,serial=S6PNNX0T123456A,ver=SVT02B6Q"
  -device VGA,bus=pcie.0,addr=0x1
  -device pcie-root-port,id=gpuport,bus=pcie.0,addr=0x2,port=0x10,chassis=1,slot=1,hotplug=off,x-speed=8,x-width=16
  -device vfio-pci,id=gpu,host=0000:03:00.0,bus=gpuport,addr=0x0.0,multifunction=on
  -device vfio-pci,id=gpu_audio,host=0000:03:00.1,bus=gpuport,addr=0x0.1
  -device vfio-pci,id=gpu_usb,host=0000:03:00.2,bus=gpuport,addr=0x0.2
  -device vfio-pci,id=gpu_ucsi,host=0000:03:00.3,bus=gpuport,addr=0x0.3
  -netdev user,id=net0,ipv6=off,hostfwd=tcp:127.0.0.1:33389-:3389,hostfwd=tcp:127.0.0.1:45987-:5985
  -device e1000e,id=eth0,netdev=net0,bus=pcie.0,addr=0x3,mac=3c:7c:3f:8a:2b:1c
  -audiodev driver=none,id=silent -device ich9-intel-hda,id=hda,bus=pcie.0,addr=0x4 -device hda-duplex,bus=hda.0,audiodev=silent
  -chardev socket,id=tpmchar,path="$W/swtpm.sock" -tpmdev emulator,id=tpm0,chardev=tpmchar -device tpm-crb,tpmdev=tpm0
  -rtc base=localtime,clock=host,driftfix=slew -vnc 127.0.0.1:1
  -qmp unix:"$W/qmp.sock",server=on,wait=off -pidfile "$W/qemu.pid"
)
printf '%q ' "$QEMU_BIN" "${args[@]}" > "$log.args"
"$QEMU_BIN" "${args[@]}" 8<&- 9<&- >> "$log-qemu.log" 2>&1
