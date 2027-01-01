source /opt/hiddify-manager/scripts/common/package_manager.sh

# The recorded version (data/packages.db) outlives this folder: without the program itself, download it again
force=""
is_installed ./telemt || force=force
download_package telemt telemt.tar.gz "" $force
if [ "$?" == "0"  ] || ! is_installed ./telemt; then
    tar -xf telemt.tar.gz || exit 1
    rm -rf telemt.tar.gz
    set_installed_version telemt
fi

