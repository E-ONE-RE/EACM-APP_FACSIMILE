CLASS lhc_/eacm/r_bp_cache DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    METHODS:
      get_global_authorizations FOR GLOBAL AUTHORIZATION
        IMPORTING
        REQUEST requested_authorizations FOR /eacm/rBpCache
        RESULT result,
      RefreshFromSAP FOR MODIFY
       keys FOR ACTION /eacm/rBpCache~RefreshFromSAP.
ENDCLASS.

CLASS lhc_/eacm/r_bp_cache IMPLEMENTATION.

  METHOD get_global_authorizations.
  ENDMETHOD.

  METHOD RefreshFromSAP.

    DATA lt_sap TYPE HASHED TABLE OF /eacm/r_bp_cache
                WITH UNIQUE KEY BusinessPartner.
    DATA lt_update TYPE TABLE FOR UPDATE /eacm/r_bp_cache.
    DATA ls_update TYPE STRUCTURE FOR UPDATE /eacm/r_bp_cache.

    LOOP AT keys ASSIGNING FIELD-SYMBOL(<key>).

      IF <key>-%is_draft = if_abap_behv=>mk-on.
        APPEND VALUE #( %tky = <key>-%tky
                        %op-%action-RefreshFromSAP = if_abap_behv=>mk-on
                        %fail-cause = if_abap_behv=>cause-unspecific )
          TO failed-/eacm/rBpCache.
        APPEND VALUE #( %tky = <key>-%tky
                        %msg = new_message_with_text(
                          severity = if_abap_behv_message=>severity-error
                          text = |BP { <key>-BusinessPartner } in bozza. Seleziona la versione attiva.| ) )
          TO reported-/eacm/rBpCache.
        CONTINUE.
      ENDIF.

      CLEAR ls_update.

      TRY.
          DATA(lo_api) = NEW /eacm/cl_api_business_partner( ).
          DATA(ls_address) = lo_api->read_with_addresses( <key>-businesspartner ).

          IF ls_address IS NOT INITIAL.
            ls_update-%tky = <key>-%tky.
            ls_update-BusinessPartner = <key>-businesspartner.
            ls_update-FirstName = ls_address-bp-first_name.
            ls_update-LastName = ls_address-bp-last_name.
            IF ls_update-FirstName IS INITIAL AND ls_update-LastName IS INITIAL AND ls_address-bp-business_partner_name IS NOT INITIAL.
              ls_update-FirstName  = ls_address-bp-business_partner_name.
            ENDIF.
            ls_update-Land1 = ls_address-addresses[ 1 ]-country.
            ls_update-City = ls_address-addresses[ 1 ]-city_name.
            ls_update-PostCode = ls_address-addresses[ 1 ]-postal_code.
            ls_update-Street = ls_address-addresses[ 1 ]-street_name.
            ls_update-HouseNum = ls_address-addresses[ 1 ]-house_number.
            ls_update-Region = ls_address-addresses[ 1 ]-region.
          ENDIF.

          LOOP AT ls_address-identification INTO DATA(ls_identification)
            WHERE bpidentificationtype(3) = 'ZCU'. "Cliente
            IF strlen( ls_identification-bpidentificationnumber ) > 4.
              IF ls_identification-bpidentificationnumber(4) = '0011'.
                ls_update-EccCustomer = ls_identification-bpidentificationnumber.
              ENDIF.
            ENDIF.
          ENDLOOP.

          TRY.
              lo_api->close( ). lo_api = NEW /eacm/cl_api_business_partner( ).
              DATA(ls_tax) = lo_api->read_with_tax_numbers( <key>-businesspartner ).
              IF ls_tax IS NOT INITIAL.
                ls_update-%tky = <key>-%tky.
                ls_update-stceg = ls_tax-vat_number.
                ls_update-stcd1 = ls_tax-tax_code.
                LOOP AT ls_tax-tax_numbers INTO DATA(ls_tax_number).
                  CASE ls_tax_number-tax_type+2(1).
                    WHEN '0'.
                      IF ls_tax-vat_number IS INITIAL.
                        ls_update-stceg = ls_tax_number-tax_number.
                      ENDIF.
                    WHEN '1'.
                      IF ls_tax-tax_code IS INITIAL.
                        ls_update-stcd1 = ls_tax_number-tax_number.
                      ENDIF.
                    WHEN '2'.
                      ls_update-Stcd2 = ls_tax_number-tax_number.
                  ENDCASE.
                ENDLOOP.
                IF ls_update-stcd1 IS INITIAL.
                  ls_update-Stcd1 = ls_update-Stceg.
                ENDIF.
              ENDIF.
            CATCH /eacm/cx_api_error ##NO_HANDLER.
          ENDTRY.
          lo_api->close( ).

          IF ls_update IS NOT INITIAL.
            ls_update-LastChangeDate = cl_abap_context_info=>get_system_date( ).
            APPEND ls_update TO lt_update.
          ENDIF.
        CATCH /eacm/cx_api_error INTO DATA(lx_api_error).
          "handle exception
          APPEND VALUE #( %tky = <key>-%tky
                          %op-%action-RefreshFromSAP = if_abap_behv=>mk-on
                          %fail-cause = if_abap_behv=>cause-unspecific )
            TO failed-/eacm/rBpCache.
          APPEND VALUE #( %tky = <key>-%tky
                          %msg = new_message_with_text(
                          severity = if_abap_behv_message=>severity-error
                          text = lx_api_error->get_text( ) ) )
            TO reported-/eacm/rBpCache.
          CONTINUE.
      ENDTRY.

    ENDLOOP.

    IF lt_update IS INITIAL.
      RETURN.
    ENDIF.

    MODIFY ENTITIES OF /eacm/r_bp_cache IN LOCAL MODE
      ENTITY /eacm/rBpCache
        UPDATE FIELDS ( FirstName LastName Land1 City PostCode Street
        HouseNum Region Stceg Stcd1 Stcd2 EccCustomer LastChangeDate )
        WITH lt_update
      FAILED DATA(ls_failed)
      REPORTED DATA(ls_reported).

    APPEND LINES OF ls_reported-/eacm/rBpCache TO reported-/eacm/rBpCache.
    LOOP AT ls_failed-/eacm/rBpCache ASSIGNING FIELD-SYMBOL(<error>).
      APPEND VALUE #( %tky = <error>-%tky
                      %op-%action-RefreshFromSAP = if_abap_behv=>mk-on
                      %fail-cause = <error>-%fail-cause )
        TO failed-/eacm/rBpCache.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
