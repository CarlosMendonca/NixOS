{
  stdenv,
  kernel,
}:
stdenv.mkDerivation {
  pname = "drm-panel-backlight-quirks-x13";
  inherit (kernel) version;

  dontUnpack = true;
  nativeBuildInputs = kernel.moduleBuildDependencies;

  buildPhase = ''
    cat > drm_panel_backlight_quirks.c <<'EOF'
    // SPDX-License-Identifier: GPL-2.0
    /*
     * Out-of-tree override of drm_panel_backlight_quirks.ko adding the
     * ASUS ROG Flow X13 GV302XI (TMX TL134ADXP01-0) min_brightness quirk.
     */
    #include <linux/array_size.h>
    #include <linux/dmi.h>
    #include <linux/export.h>
    #include <linux/module.h>
    #include <drm/drm_edid.h>
    #include <drm/drm_utils.h>

    struct drm_panel_match {
    	enum dmi_field field;
    	const char * const value;
    };

    struct drm_get_panel_backlight_quirk {
    	struct drm_panel_match dmi_match;
    	struct drm_panel_match dmi_match_other;
    	struct drm_edid_ident ident;
    	struct drm_panel_backlight_quirk quirk;
    };

    static const struct drm_get_panel_backlight_quirk drm_panel_min_backlight_quirks[] = {
    	/* ASUS ROG Flow X13 GV302XI (Tianma 13.4" 2560x1600 165Hz) */
    	{
    		.dmi_match.field = DMI_SYS_VENDOR,
    		.dmi_match.value = "ASUSTeK COMPUTER INC.",
    		.dmi_match_other.field = DMI_PRODUCT_FAMILY,
    		.dmi_match_other.value = "ROG Flow X13",
    		.ident.panel_id = drm_edid_encode_panel_id('T', 'M', 'X', 0x0001),
    		.ident.name = "TL134ADXP01-0",
    		.quirk = { .min_brightness = 1, },
    	},
    };

    static bool drm_panel_min_backlight_quirk_matches(
    	const struct drm_get_panel_backlight_quirk *quirk,
    	const struct drm_edid *edid)
    {
    	if (quirk->dmi_match.field &&
    	    !dmi_match(quirk->dmi_match.field, quirk->dmi_match.value))
    		return false;

    	if (quirk->dmi_match_other.field &&
    	    !dmi_match(quirk->dmi_match_other.field,
    		       quirk->dmi_match_other.value))
    		return false;

    	if (quirk->ident.panel_id && !drm_edid_match(edid, &quirk->ident))
    		return false;

    	return true;
    }

    const struct drm_panel_backlight_quirk *
    drm_get_panel_backlight_quirk(const struct drm_edid *edid)
    {
    	const struct drm_get_panel_backlight_quirk *quirk;
    	size_t i;

    	if (!IS_ENABLED(CONFIG_DMI))
    		return ERR_PTR(-ENODATA);

    	if (!edid)
    		return ERR_PTR(-EINVAL);

    	for (i = 0; i < ARRAY_SIZE(drm_panel_min_backlight_quirks); i++) {
    		quirk = &drm_panel_min_backlight_quirks[i];

    		if (drm_panel_min_backlight_quirk_matches(quirk, edid)) {
    			pr_info("drm_panel_backlight_quirks: applying min_brightness=%u for %s\n",
    				quirk->quirk.min_brightness,
    				quirk->ident.name ? quirk->ident.name : "panel");
    			return &quirk->quirk;
    		}
    	}

    	return ERR_PTR(-ENODATA);
    }
    EXPORT_SYMBOL(drm_get_panel_backlight_quirk);

    MODULE_DESCRIPTION("Quirks for panel backlight overrides (X13 override)");
    MODULE_LICENSE("GPL");
    EOF

    cat > Makefile <<'EOF'
    obj-m += drm_panel_backlight_quirks.o
    EOF

    make -C ${kernel.dev}/lib/modules/${kernel.modDirVersion}/build M=$PWD modules
  '';

  installPhase = ''
    install -D -m 644 drm_panel_backlight_quirks.ko \
      $out/lib/modules/${kernel.modDirVersion}/updates/drm_panel_backlight_quirks.ko
  '';
}
