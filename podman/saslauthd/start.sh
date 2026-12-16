source /config/podman/common/common.sh
stop_container saslauthd
if [ ! -d $datadir/run/saslauthd ]; then
  mkdir -p  $datadir/run/saslauthd
fi
chmod 755 $datadir/run/saslauthd
podman create --replace --network ipv6 --ip6 fd00::9 --ip 10.89.0.9 -h $(hostname) \
$label \
-v /etc/passwd:/etc/passwd:ro \
-v /etc/shadow:/etc/shadow:ro \
-v /etc/gshadow:/etc/gshadow:ro \
-v $gitlocation/etc/sasl2:/etc/sasl2:ro,z \
-v $datadir/run/saslauthd:/run/saslauthd:z \
--mount=type=bind,src=/dev/log,dst=/dev/log \
--name=saslauthd \
$registry/saslauthd-root:latest
sleep 3
configure_systemd_service saslauthd
