CLASS /eacm/cl_faciva_filling DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES if_apj_rt_run.
    METHODS carica_ecc_customer.
    METHODS ecc_customer_to_do.

  PROTECTED SECTION.
  PRIVATE SECTION.
    METHODS carica_faciva.
    METHODS carica_clienti.
    METHODS fix_zwaersp.
ENDCLASS.



CLASS /eacm/cl_faciva_filling IMPLEMENTATION.


  METHOD if_apj_rt_run~execute.
*    carica_faciva( ).
*    carica_clienti( ).
    carica_ecc_customer( ).
    ecc_customer_to_do( ).
*    fix_zwaersp( ).
  ENDMETHOD.


  METHOD carica_clienti.

    SELECT FROM /eacm/prdo AS do
    INNER JOIN /eacm/zzbsctrans AS tran
    ON do~belnr = tran~belnr
    AND do~gjahr = tran~gjahr
    FIELDS do~gjahr, do~belnr, tran~kunnr
    WHERE kunrg = @space
    INTO TABLE @DATA(lt_do).

    SORT lt_do BY gjahr belnr.
    DELETE ADJACENT DUPLICATES FROM lt_do COMPARING gjahr belnr.
    LOOP AT lt_do INTO DATA(ls_do).

      UPDATE /eacm/prdo
      SET kunrg = @ls_do-kunnr,
        knrza = @ls_do-kunnr
        WHERE belnr = @ls_do-belnr
        AND gjahr = @ls_do-gjahr.
    ENDLOOP.

  ENDMETHOD.


  METHOD carica_faciva.


    "seleziono i record che non hanno dati in FACIVA
    "sono sicuramente generati con il vecchio programma

    SELECT FROM /eacm/zprim AS fac
    LEFT JOIN /eacm/faciva AS iva
    ON fac~bukrs = iva~bukrs
    AND fac~gjahr = iva~gjahr
    AND fac~zidfs = iva~zidfs
    FIELDS fac~bukrs, fac~gjahr, fac~zidfs, fac~mwskz, fac~kalsm, fac~waerk,
           fac~zimprv, fac~zimiva
    WHERE fac~mwskz <> @space
*    AND fac~gjahr = 2026
    AND iva~zidfs IS NULL
    INTO TABLE @DATA(lt_zprim).

    DATA ls_faciva TYPE /eacm/faciva.

    LOOP AT lt_zprim INTO DATA(ls_zprim).

      ls_faciva = VALUE /eacm/faciva(
          bukrs = ls_zprim-bukrs
          gjahr = ls_zprim-gjahr
          zidfs = ls_zprim-zidfs
          mwskz = ls_zprim-mwskz
          kalsm = ls_zprim-kalsm
*        percentuale = ls_zprim-
          imponibile = ls_zprim-zimprv
          imposta = ls_zprim-zimiva
          imponibile_vs = ls_zprim-zimprv
          waerk = ls_zprim-waerk
      ).

      SELECT SINGLE FROM /eacm/t_taxrate
      FIELDS msatz
      WHERE bukrs = @ls_faciva-bukrs
      AND mwskz = @ls_faciva-mwskz
      INTO @ls_faciva-percentuale.
      IF sy-subrc = 0 AND ls_faciva-percentuale <> 0.
        INSERT INTO /eacm/faciva VALUES @ls_faciva.

        UPDATE /eacm/facspos
        SET mwskz = @ls_faciva-mwskz, kalsm = @ls_zprim-kalsm, msatz = @ls_faciva-percentuale
        WHERE bukrs = @ls_zprim-bukrs
          AND gjahr = @ls_zprim-gjahr
          AND zidfs = @ls_zprim-zidfs.
      ENDIF.



    ENDLOOP.

  ENDMETHOD.

  METHOD carica_ecc_customer.
    CONSTANTS lc_test TYPE abap_bool VALUE abap_true.

    DATA lv_updated TYPE i VALUE 0.

    " Seleziona i BP con ECC_CUSTOMER vuoto e una corrispondenza univoca.
    SELECT b~business_partner,
           MIN( t~kunnr_sender ) AS ecc_customer
      FROM /eacm/bp_cache AS b
      INNER JOIN /eacm/zzbsctrans AS t
        ON t~kunnr = b~business_partner
      WHERE ( b~ecc_customer = ' '
              OR b~ecc_customer IS NULL )
        AND t~kunnr <> ' '
        AND t~kunnr_sender <> ' '
      GROUP BY b~business_partner
      HAVING COUNT( DISTINCT t~kunnr_sender ) = 1
      INTO TABLE @DATA(lt_updates).

*    out->write( |Record da aggiornare: { lines( lt_updates ) }| ).
*
*    IF lc_test = abap_true.
*      out->write( 'Modalita test: nessuna modifica eseguita.' ).
*      out->write( lt_updates ).
*      RETURN.
*    ENDIF.

    TRY.

        LOOP AT lt_updates INTO DATA(ls_update).

          " Modifica solo ECC_CUSTOMER.
          " Ricontrolla che sia ancora vuoto al momento della scrittura.
          UPDATE /eacm/bp_cache
            SET ecc_customer = @ls_update-ecc_customer
            WHERE business_partner = @ls_update-business_partner
              AND ecc_customer <> @ls_update-ecc_customer.

          lv_updated = lv_updated + sy-dbcnt.

        ENDLOOP.

        COMMIT WORK.

*        out->write( |Record effettivamente aggiornati: { lv_updated }| ).

      CATCH cx_sy_open_sql_db INTO DATA(lx_sql).

        ROLLBACK WORK.

*        out->write( 'Aggiornamento annullato per errore SQL.' ).
*        out->write( lx_sql->get_text( ) ).

    ENDTRY.

  ENDMETHOD.


  METHOD ecc_customer_to_do.
    SELECT FROM /eacm/bp_cache
    FIELDS business_partner, ecc_customer
    WHERE ecc_customer <> @space
    INTO TABLE @DATA(lt_bp).

    TRY.
        LOOP AT lt_bp INTO DATA(ls_bp).

          "valorizzo il vecchio cliente per le stampe
          UPDATE /eacm/prdo
          SET ecc_customer = @ls_bp-ecc_customer
          WHERE kunrg = @ls_bp-business_partner
          AND ecc_customer <> @ls_bp-ecc_customer.

          "valorizzo il nuovo cliente per il maturatore
          UPDATE /eacm/prdo
          SET knrza = @ls_bp-business_partner
          WHERE knrza = @ls_bp-ecc_customer
          AND gjahr BETWEEN 2025 AND 2026
          AND zcanv <> @space.

        ENDLOOP.

        COMMIT WORK.
      CATCH cx_sy_open_sql_db INTO DATA(lx_sql).
        ROLLBACK WORK.
    ENDTRY.

  ENDMETHOD.

  METHOD fix_zwaersp.
    UPDATE /eacm/zprdp
    SET zwaersp = 'EUR', zkurrfp = 1
    WHERE zidfs <> 0.
  ENDMETHOD.

ENDCLASS.
