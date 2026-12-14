SKIPUNZIP=0
ui_print "- Ultimate ROM mobile data fix (telephony-common.jar)"
ui_print "- Replaces /system/framework/telephony-common.jar systemlessly"
set_perm_recursive $MODPATH/system 0 0 0755 0644
