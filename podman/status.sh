for p in *; do 
  if [ -d $p ] && [[ ! "$p" =~ "common" ]] && [[ ! "$p" =~ "builddcc" ]] ; then 
    printf "%-11s" $p
    if $(podman ps | grep -q $p); then 
      echo " UP"
    else
      echo " XXX"
    fi 
  fi
done
