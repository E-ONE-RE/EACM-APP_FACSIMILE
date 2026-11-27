CLASS /eacm/cl_fill_bp_cache DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .
  PUBLIC SECTION.

    INTERFACES if_apj_rt_run .
    METHODS run RAISING cx_apj_rt_content.

  PROTECTED SECTION.

  PRIVATE SECTION.
    TYPES BEGIN OF ty_bplog.
    TYPES business_partner TYPE bp_partner.
    TYPES mapping TYPE abap_bool.
    TYPES name TYPE abap_bool.
    TYPES address TYPE abap_bool.
    TYPES fiscale TYPE abap_bool.
    TYPES END OF ty_bplog.
    TYPES tt_bplog TYPE STANDARD TABLE OF ty_bplog
        WITH EMPTY KEY.

    METHODS check_mapping
      CHANGING
        ct_bplog TYPE tt_bplog.
    METHODS build_html
      IMPORTING
        it_bplog       TYPE /eacm/cl_fill_bp_cache=>tt_bplog
      RETURNING
        VALUE(rv_html) TYPE string.
    METHODS send_mail
      IMPORTING
        it_bplog TYPE /eacm/cl_fill_bp_cache=>tt_bplog
      RAISING
        cx_apj_rt_content.
    METHODS check_fiscaldata
      CHANGING
        ct_bplog TYPE /eacm/cl_fill_bp_cache=>tt_bplog.
    METHODS check_address
      CHANGING
        ct_bplog TYPE /eacm/cl_fill_bp_cache=>tt_bplog.
    METHODS check_name
      CHANGING
        ct_bplog TYPE /eacm/cl_fill_bp_cache=>tt_bplog.

ENDCLASS.



CLASS /eacm/cl_fill_bp_cache IMPLEMENTATION.


  METHOD if_apj_rt_run~execute.

    TRY.
        run( ).

      CATCH cx_apj_rt_content INTO DATA(lo_cx).
        "handle exception
        RAISE EXCEPTION TYPE cx_apj_rt_content EXPORTING previous = lo_cx.
    ENDTRY.
  ENDMETHOD.


  METHOD run.

    DATA lt_bplog TYPE tt_bplog.
    CLEAR lt_bplog[].

    "verifica cliente non presente in bp_cache
    check_mapping( CHANGING ct_bplog = lt_bplog ).

    "verifica ragione sociale partner
    check_name( CHANGING ct_bplog = lt_bplog ).

    "verifica indirizzo partner
    check_address( CHANGING ct_bplog = lt_bplog ).

    "verifica dati fiscali partner
    check_fiscaldata( CHANGING ct_bplog = lt_bplog ).

    "invio email
    send_mail( lt_bplog ).



*    SELECT FROM /eacm/bp_cache                          "#EC CI_NOWHERE
*    FIELDS *
*    INTO TABLE @DATA(lt_bp_cache).
*
*    LOOP AT lt_bp_cache INTO DATA(ls_bp_cache).
*      TRY.
*          DATA(lo_api) = NEW /eacm/cl_api_business_partner( ).
*          DATA(ls_address) = lo_api->read_with_addresses( ls_bp_cache-business_partner ).
*          lo_api->close( ). CLEAR lo_api.
*          IF ls_bp_cache-last_change_date = ls_address-bp-last_change_date OR ls_address IS INITIAL.
*            CONTINUE.
*          ENDIF.
*          ls_bp_cache-first_name = ls_address-bp-first_name.
*          ls_bp_cache-last_name = ls_address-bp-last_name.
*          IF ls_bp_cache-first_name IS INITIAL AND ls_bp_cache-last_name IS INITIAL.
*            ls_bp_cache-first_name = ls_address-bp-business_partner_name.
*          ENDIF.
*          ls_bp_cache-land1 = ls_address-addresses[ 1 ]-country.
*          ls_bp_cache-city = ls_address-addresses[ 1 ]-city_name.
*          ls_bp_cache-post_code = ls_address-addresses[ 1 ]-postal_code.
*          ls_bp_cache-street = ls_address-addresses[ 1 ]-street_name.
*          ls_bp_cache-house_num = ls_address-addresses[ 1 ]-house_number.
*          ls_bp_cache-region = ls_address-addresses[ 1 ]-region.
**          ls_bp_cache-stceg = ls_address-bp-.
**          ls_bp_cache-stcd1 = .
*          ls_bp_cache-last_change_date = ls_address-bp-last_change_date.
*          "/TAX
*          TRY.
*              lo_api = NEW /eacm/cl_api_business_partner( ).
*              DATA(ls_tax) = lo_api->read_with_tax_numbers( ls_bp_cache-business_partner ).
*              lo_api->close( ). CLEAR lo_api.
*            CATCH /eacm/cx_api_error INTO DATA(lx).
*              DATA(msg) = lx->get_text( ).
*              CONTINUE.
*          ENDTRY.
*          ls_bp_cache-stceg = ls_tax-vat_number.
*          ls_bp_cache-stcd1 = ls_tax-tax_code.
*          LOOP AT ls_tax-tax_numbers INTO DATA(ls_tax_number).
*            CASE ls_tax_number-tax_type+2(1).
*              WHEN '0'.
*                IF ls_tax-vat_number IS INITIAL.
*                  ls_bp_cache-stceg = ls_tax_number-tax_number.
*                ENDIF.
*              WHEN '1'.
*                IF ls_tax-tax_code IS INITIAL.
*                  ls_bp_cache-stcd1 = ls_tax_number-tax_number.
*                ENDIF.
*              WHEN '2'.
*                ls_bp_cache-stcd2 = ls_tax_number-tax_number.
*            ENDCASE.
*          ENDLOOP.
*          IF ls_bp_cache-stcd1 IS INITIAL.
*            ls_bp_cache-stcd1 = ls_bp_cache-stceg.
*          ENDIF.
*          "\TAX
*          MODIFY /eacm/bp_cache FROM  @ls_bp_cache.
*        CATCH /eacm/cx_api_error INTO lx.
*          msg = lx->get_text( ).
*          CONTINUE.
*      ENDTRY.
*    ENDLOOP.
*
**    RETURN.
***********************************************************************
*    "Fornitori nuovi
*    SELECT FROM /eacm/zpraa AS zpraa
*    LEFT JOIN /eacm/bp_cache AS bp
*    ON zpraa~lifnr = bp~business_partner
*    FIELDS DISTINCT lifnr AS business_partner
*    WHERE bp~business_partner IS NULL
*    INTO TABLE @DATA(lt_bp).
*
*    "Clienti nuovi
*    SELECT FROM /eacm/prdo AS do
*    LEFT JOIN /eacm/bp_cache AS bp
*    ON do~kunrg = bp~business_partner
*    FIELDS DISTINCT kunrg AS business_partner
*    WHERE bp~business_partner IS NULL
*    APPENDING TABLE @lt_bp.
*
*    "Destinatari merci
*    SELECT FROM /eacm/prdo AS do
*    LEFT JOIN /eacm/bp_cache AS bp
*    ON do~zdest = bp~business_partner
*    FIELDS DISTINCT zdest AS business_partner
*    WHERE bp~business_partner IS NULL
*    APPENDING TABLE @lt_bp.
*
*    DELETE lt_bp WHERE business_partner = space.
*    SORT lt_bp BY business_partner.
*    DELETE ADJACENT DUPLICATES FROM lt_bp COMPARING business_partner.
*
**    DATA ls_bp_cache TYPE /eacm/bp_cache.
*
*    LOOP AT lt_bp INTO DATA(ls_bp).
*      CLEAR ls_bp_cache.
*
*      TRY.
*          lo_api = NEW /eacm/cl_api_business_partner( ).
*          ls_address = lo_api->read_with_addresses( ls_bp-business_partner ).
*          IF ls_address IS INITIAL.
*            CONTINUE.
*          ENDIF.
*          ls_tax = NEW /eacm/cl_api_business_partner( )->read_with_tax_numbers( ls_bp-business_partner ).
*          ls_bp_cache-business_partner = ls_bp-business_partner.
*          ls_bp_cache-first_name = ls_address-bp-first_name.
*          ls_bp_cache-last_name = ls_address-bp-last_name.
*          ls_bp_cache-land1 = ls_address-addresses[ 1 ]-country.
*          ls_bp_cache-city = ls_address-addresses[ 1 ]-city_name.
*          ls_bp_cache-post_code = ls_address-addresses[ 1 ]-postal_code.
*          ls_bp_cache-street = ls_address-addresses[ 1 ]-street_name.
*          ls_bp_cache-house_num = ls_address-addresses[ 1 ]-house_number.
*          ls_bp_cache-region = ls_address-addresses[ 1 ]-region.
**          ls_bp_cache-stceg = ls_address-bp-.
**          ls_bp_cache-stcd1 = .
*          ls_bp_cache-last_change_date = ls_address-bp-last_change_date.
*          "/TAX
*          ls_bp_cache-stceg = ls_tax-vat_number.
*          ls_bp_cache-stcd1 = ls_tax-tax_code.
*          LOOP AT ls_tax-tax_numbers INTO ls_tax_number.
*            CASE ls_tax_number-tax_type+2(1).
*              WHEN '0'.
*                IF ls_tax-vat_number IS INITIAL.
*                  ls_bp_cache-stceg = ls_tax_number-tax_number.
*                ENDIF.
*              WHEN '1'.
*                IF ls_tax-tax_code IS INITIAL.
*                  ls_bp_cache-stcd1 = ls_tax_number-tax_number.
*                ENDIF.
*              WHEN '2'.
*                ls_bp_cache-stcd2 = ls_tax_number-tax_number.
*            ENDCASE.
*          ENDLOOP.
*          IF ls_bp_cache-stcd1 IS INITIAL.
*            ls_bp_cache-stcd1 = ls_bp_cache-stceg.
*          ENDIF.
*          "\TAX
*          INSERT /eacm/bp_cache FROM  @ls_bp_cache.
*        CATCH /eacm/cx_api_error INTO lx.
*          msg = lx->get_text( ).
*          CONTINUE.
*      ENDTRY.

*    ENDLOOP.

  ENDMETHOD.

  METHOD check_mapping.

    SELECT FROM /eacm/prdo AS do
    LEFT JOIN /eacm/bp_cache AS bp
    ON bp~business_partner = do~kunrg
    FIELDS DISTINCT kunrg
    WHERE do~gjahr >= 2026
    AND bp~business_partner IS NULL
    INTO TABLE @DATA(lt_partners).

    SELECT FROM /eacm/prdo AS do
    LEFT JOIN /eacm/bp_cache AS bp
    ON bp~business_partner = do~knrza
    FIELDS DISTINCT knrza
    WHERE do~gjahr >= 2026
    AND bp~business_partner IS NULL
    APPENDING TABLE @lt_partners.

    SELECT FROM /eacm/prdo AS do
    LEFT JOIN /eacm/bp_cache AS bp
    ON bp~ecc_customer = do~ecc_customer
    FIELDS DISTINCT do~ecc_customer AS kunrg
    WHERE do~gjahr >= 2026
    AND bp~business_partner IS NULL
    APPENDING TABLE @lt_partners.

    SORT lt_partners BY kunrg.
    DELETE ADJACENT DUPLICATES FROM lt_partners COMPARING kunrg.

    ct_bplog = VALUE tt_bplog(
      BASE ct_bplog
      FOR ls_partners IN lt_partners
      ( business_partner = ls_partners-kunrg
        mapping          = abap_true )
    ).

  ENDMETHOD.


  METHOD check_name.

    SELECT FROM /eacm/bp_cache
    FIELDS business_partner
    WHERE first_name = @space AND last_name = @space
    INTO TABLE @DATA(lt_bp).

    LOOP AT lt_bp INTO DATA(ls_bp).

      READ TABLE ct_bplog ASSIGNING FIELD-SYMBOL(<log>)
      WITH KEY business_partner = ls_bp-business_partner.
      IF sy-subrc = 0.
        <log>-name = abap_true.
      ELSE.
        APPEND VALUE ty_bplog(
          business_partner = ls_bp-business_partner
          name             = abap_true
        ) TO ct_bplog.
      ENDIF.

    ENDLOOP.

  ENDMETHOD.


  METHOD check_address.

    SELECT FROM /eacm/bp_cache
    FIELDS business_partner
    WHERE land1 = @space OR street = @space OR city = @space
    INTO TABLE @DATA(lt_bp).

    LOOP AT lt_bp INTO DATA(ls_bp).

      READ TABLE ct_bplog ASSIGNING FIELD-SYMBOL(<log>)
      WITH KEY business_partner = ls_bp-business_partner.
      IF sy-subrc = 0.
        <log>-address = abap_true.
      ELSE.
        APPEND VALUE ty_bplog(
          business_partner = ls_bp-business_partner
          address             = abap_true
        ) TO ct_bplog.
      ENDIF.

    ENDLOOP.

  ENDMETHOD.


  METHOD check_fiscaldata.

    SELECT FROM /eacm/bp_cache
    FIELDS business_partner
    WHERE stceg = @space AND stcd1 = @space AND stcd2 = @space
    INTO TABLE @DATA(lt_bp).

    LOOP AT lt_bp INTO DATA(ls_bp).

      READ TABLE ct_bplog ASSIGNING FIELD-SYMBOL(<log>)
      WITH KEY business_partner = ls_bp-business_partner.
      IF sy-subrc = 0.
        <log>-fiscale = abap_true.
      ELSE.
        APPEND VALUE ty_bplog(
          business_partner = ls_bp-business_partner
          fiscale             = abap_true
        ) TO ct_bplog.
      ENDIF.

    ENDLOOP.

  ENDMETHOD.


  METHOD send_mail.

    IF it_bplog[] IS INITIAL.
      RETURN.
    ENDIF.

    SELECT SINGLE FROM /eacm/a24mailc
    FIELDS *
    WHERE config_id = 'PARTNER'
    INTO @DATA(ls_config).

    IF ls_config-active = abap_false.
      RETURN.
    ENDIF.

    IF ls_config-recipient IS INITIAL.
      RETURN.
    ENDIF.

    DATA(lv_prefix) = COND string(
      WHEN ls_config-subject_prefix IS INITIAL
      THEN `[BP]`
      ELSE CONV string( ls_config-subject_prefix ) ).

    DATA(lv_subject) = |{ lv_prefix } Anomalie riscontrate su business partner|.

    DATA(lv_html) = build_html( it_bplog ).

    TRY.
        DATA(lo_mail) =
          cl_bcs_mail_message=>create_instance( ).

        IF ls_config-sender IS NOT INITIAL.
          lo_mail->set_sender( CONV #( ls_config-sender ) ).
        ENDIF.


        DATA lt_recipients TYPE STANDARD TABLE OF string
                           WITH EMPTY KEY.
        DATA(lv_recipients) = CONV string( ls_config-recipient ).

        SPLIT lv_recipients AT ';'
          INTO TABLE lt_recipients.

        LOOP AT lt_recipients INTO DATA(lv_recipient).

          " Elimina eventuali spazi intorno all'indirizzo
          CONDENSE lv_recipient.

          IF lv_recipient IS INITIAL.
            CONTINUE.
          ENDIF.

          lo_mail->add_recipient(
            CONV #( lv_recipient )
          ).

        ENDLOOP.

        lo_mail->set_subject( CONV #( lv_subject ) ).

        lo_mail->set_main(
          cl_bcs_mail_textpart=>create_text_html(
            lv_html ) ).

        lo_mail->send( ).

      CATCH cx_bcs_mail INTO DATA(lx_mail).
        RAISE EXCEPTION TYPE cx_apj_rt_content
          EXPORTING
            previous = lx_mail.
    ENDTRY.

  ENDMETHOD.


  METHOD build_html.

    DATA(lv_count) = lines( it_bplog ).

    rv_html =
      |<!DOCTYPE html>| &&
      |<html><head><meta charset="UTF-8"></head>| &&
      |<body style="font-family:Arial,sans-serif;| &&
      |font-size:13px;color:#333333;">| &&

      |<p>Ciao,</p>| &&
      |<p>il job automatico di verifica dei business partner | &&
      |in ambiente BTP ha rilevato le seguenti problematiche.</p>| &&

      |<p>Totale business partner: <b>{ lv_count }</b></p>| &&

      |<table style="border-collapse:collapse;| &&
      |width:100%;max-width:850px;font-size:13px;">| &&

      |<thead><tr style="background-color:#24527A;color:#FFFFFF;">| &&
      |<th style="padding:10px;border:1px solid #CCCCCC;| &&
      |text-align:left;">Business Partner</th>| &&
      |<th style="padding:10px;border:1px solid #CCCCCC;">Mapping</th>| &&
      |<th style="padding:10px;border:1px solid #CCCCCC;">Nome</th>| &&
      |<th style="padding:10px;border:1px solid #CCCCCC;">Indirizzo</th>| &&
      |<th style="padding:10px;border:1px solid #CCCCCC;">Dati fiscali</th>| &&
      |</tr></thead><tbody>|.

    LOOP AT it_bplog ASSIGNING FIELD-SYMBOL(<ls_bp>).

      DATA(lv_bgcolor) = COND string(
        WHEN sy-tabix MOD 2 = 0 THEN '#F2F5F8'
        ELSE '#FFFFFF' ).

      DATA(lv_partner) = escape(
        val    = CONV string( <ls_bp>-business_partner )
        format = cl_abap_format=>e_html_text ).

      DATA(lv_mapping) = COND string(
        WHEN <ls_bp>-mapping = abap_true THEN 'X'
        ELSE '' ).

      DATA(lv_name) = COND string(
        WHEN <ls_bp>-name = abap_true THEN 'X'
        ELSE '' ).

      DATA(lv_address) = COND string(
        WHEN <ls_bp>-address = abap_true THEN 'X'
        ELSE '' ).

      DATA(lv_fiscale) = COND string(
        WHEN <ls_bp>-fiscale = abap_true THEN 'X'
        ELSE '' ).

      rv_html = rv_html &&

        |<tr style="background-color:{ lv_bgcolor };">| &&

        |<td style="padding:8px;border:1px solid #DDDDDD;">| &&
        |{ lv_partner }</td>| &&

        |<td style="padding:8px;border:1px solid #DDDDDD;| &&
        |text-align:center;color:#CC0000;font-weight:bold;">| &&
        |{ lv_mapping }</td>| &&

        |<td style="padding:8px;border:1px solid #DDDDDD;| &&
        |text-align:center;color:#CC0000;font-weight:bold;">| &&
        |{ lv_name }</td>| &&

        |<td style="padding:8px;border:1px solid #DDDDDD;| &&
        |text-align:center;color:#CC0000;font-weight:bold;">| &&
        |{ lv_address }</td>| &&

        |<td style="padding:8px;border:1px solid #DDDDDD;| &&
        |text-align:center;color:#CC0000;font-weight:bold;">| &&
        |{ lv_fiscale }</td>| &&

        |</tr>|.

    ENDLOOP.

    rv_html = rv_html &&
      |</tbody></table>| &&
      |<p style="margin-top:25px;color:#777777;font-size:11px;">| &&
      |Messaggio generato automaticamente| &&
      |</p>| &&
      |</body></html>|.

  ENDMETHOD.


ENDCLASS.
