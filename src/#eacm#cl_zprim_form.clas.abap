CLASS /eacm/cl_zprim_form DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    CLASS-METHODS generate_and_store
      IMPORTING
        iv_bukrs TYPE /eacm/zprim-bukrs
        iv_gjahr TYPE /eacm/zprim-gjahr
        iv_zidfs TYPE /eacm/zprim-zidfs
      RAISING
        cx_fp_fdp_error
        cx_fp_form_reader
        cx_fp_ads_util
        /eacm/cx_facdett_pdf.
    CLASS-METHODS generate_and_store_dett
      IMPORTING
        iv_bukrs TYPE /eacm/zprim-bukrs
        iv_gjahr TYPE /eacm/zprim-gjahr
        iv_zidfs TYPE /eacm/zprim-zidfs
      RAISING
        cx_fp_fdp_error
        cx_fp_form_reader
        cx_fp_ads_util
        /eacm/cx_facdett_pdf.
    CLASS-METHODS get_pdf
      IMPORTING
                iv_bukrs              TYPE /eacm/zprim-bukrs
                iv_gjahr              TYPE /eacm/zprim-gjahr
                iv_zidfs              TYPE /eacm/zprim-zidfs
                iv_service_definition TYPE if_fp_fdp_api=>ty_service_definition
                iv_formname           TYPE fpname
      RETURNING VALUE(rv_pdf)         TYPE xstring
      RAISING
                cx_fp_fdp_error
                cx_fp_form_reader
                cx_fp_ads_util
                /eacm/cx_facdett_pdf.
    CLASS-METHODS get_pdfd
      IMPORTING
                iv_bukrs      TYPE /eacm/zprim-bukrs
                iv_gjahr      TYPE /eacm/zprim-gjahr
                iv_zidfs      TYPE /eacm/zprim-zidfs
      RETURNING VALUE(rv_pdf) TYPE xstring
      RAISING
                cx_fp_fdp_error
                cx_fp_form_reader
                cx_fp_ads_util.
  PROTECTED SECTION.
  PRIVATE SECTION.

    CONSTANTS gc_dett_rows_per_part TYPE i VALUE 1000.
    CONSTANTS gc_dett_trace_level TYPE i VALUE 0.
    CONSTANTS gc_pdf_prefix TYPE x LENGTH 5 VALUE '255044462D'.

    TYPES ty_xml_nodes TYPE STANDARD TABLE OF REF TO if_ixml_node
      WITH EMPTY KEY.
    TYPES:
      BEGIN OF ty_dett_client,
        code       TYPE string,
        details    TYPE ty_xml_nodes,
        container  TYPE REF TO if_ixml_node,
        active     TYPE REF TO if_ixml_node,
        show_total TYPE REF TO if_ixml_node,
      END OF ty_dett_client.
    TYPES ty_dett_clients TYPE STANDARD TABLE OF ty_dett_client
      WITH EMPTY KEY.

    CLASS-METHODS render_dett_chunked
      IMPORTING
                iv_xml_data   TYPE xstring
                iv_xdp_layout TYPE xstring
      RETURNING VALUE(rv_pdf) TYPE xstring
      RAISING   /eacm/cx_facdett_pdf.

    CLASS-METHODS render_dett_part
      IMPORTING
                io_document   TYPE REF TO if_ixml_document
                iv_xdp_layout TYPE xstring
                iv_label      TYPE string
      EXPORTING
                ev_pdf        TYPE xstring
                ev_pages      TYPE i
      RAISING   /eacm/cx_facdett_pdf.

    CLASS-METHODS xml_children
      IMPORTING
                io_parent       TYPE REF TO if_ixml_node
                iv_name         TYPE string
      RETURNING VALUE(rt_nodes) TYPE ty_xml_nodes.

    CLASS-METHODS xml_one
      IMPORTING
                io_parent      TYPE REF TO if_ixml_node
                iv_name        TYPE string
      RETURNING VALUE(ro_node) TYPE REF TO if_ixml_node
      RAISING   /eacm/cx_facdett_pdf.

    CLASS-METHODS xml_clear_children
      IMPORTING io_parent TYPE REF TO if_ixml_node.

    CLASS-METHODS xml_add_value
      IMPORTING
                io_document    TYPE REF TO if_ixml_document
                io_parent      TYPE REF TO if_ixml_node
                iv_name        TYPE string
                iv_value       TYPE string
      RETURNING VALUE(ro_node) TYPE REF TO if_ixml_node.

    CLASS-METHODS xml_set_value
      IMPORTING
        io_document TYPE REF TO if_ixml_document
        io_node     TYPE REF TO if_ixml_node
        iv_value    TYPE string.

ENDCLASS.



CLASS /EACM/CL_ZPRIM_FORM IMPLEMENTATION.


  METHOD get_pdf.
    DATA(lo_fdp_api) = cl_fp_fdp_services=>get_instance(
      iv_max_depth          = 2
*      iv_service_definition = '/EACM/SV_ZPRIM'
      iv_service_definition = iv_service_definition
    ).

    DATA(lt_keys) = lo_fdp_api->get_keys( ).

    lt_keys[ name = 'BUKRS' ]-value = iv_bukrs.
    lt_keys[ name = 'ZIDFS' ]-value = iv_zidfs.
    IF iv_service_definition = '/EACM/SV_ZPRIM'.
      lt_keys[ name = 'GJAHR' ]-value = iv_gjahr.
    ELSE.
      SELECT SINGLE FROM /eacm/zprim
      FIELDS zamcf
      WHERE bukrs = @iv_bukrs
      AND zidfs = @iv_zidfs
      AND gjahr = @iv_gjahr
      INTO @DATA(lv_zamcf).
      lt_keys[ name = 'ZAMCF' ]-value = lv_zamcf.
    ENDIF.

    DATA(lv_data) = lo_fdp_api->read_to_xml_v2(
      it_select = lt_keys
    ).
*rv_pdf = lv_data. return.
    IF lv_data IS INITIAL.
      CLEAR rv_pdf.
      RETURN.
    ENDIF.

    DATA(lo_reader) = cl_fp_form_reader=>create_form_reader(
*      '/EACM/FR_ZPRIM'
      iv_formname
    ).

    DATA(ls_layout) = lo_reader->get_layout( ).

    "The heavy detail form is rendered in parts. No database writes here.
    IF iv_formname = '/EACM/FR_ZPRIM_DETT'.
      rv_pdf = render_dett_chunked(
        iv_xml_data   = lv_data
        iv_xdp_layout = ls_layout ).
      RETURN.
    ENDIF.

    DATA: lv_pages        TYPE i,
          lv_trace_string TYPE string.

*    TRY.
    cl_fp_ads_util=>render_pdf(
      EXPORTING
        iv_xml_data   = lv_data
        iv_xdp_layout = ls_layout
*        iv_locale     = 'en_US'
        iv_locale     = 'it_IT'
      IMPORTING
        ev_pdf        = rv_pdf
        ev_pages        = lv_pages
        ev_trace_string = lv_trace_string
    ).
*      CATCH cx_root INTO DATA(lo_root).
*        DATA(msg) = lo_root->get_longtext( ).
*    ENDTRY.


  ENDMETHOD.


  METHOD render_dett_chunked.

    DATA lt_clients TYPE ty_dett_clients.
    DATA lv_expected_rows TYPE i.
    DATA lv_rendered_rows TYPE i.
    DATA lv_part_count TYPE i.
    DATA lv_total_pages TYPE i.
    DATA lv_part_pdf TYPE xstring.
    DATA lv_pages TYPE i.

    "Reject an old layout, which would repeat totals and page numbers.
    DATA(lv_layout_text) = cl_abap_conv_codepage=>create_in( )->convert(
      source = iv_xdp_layout ).
    IF lv_layout_text NS 'FACDETT_CHUNK_V1'.
      RAISE EXCEPTION NEW /eacm/cx_facdett_pdf( iv_text = 'Importare il form FACDETT_SRV.xdp predisposto per FACDETT_CHUNK_V1.' ).
    ENDIF.
    CLEAR lv_layout_text.

    IF gc_dett_rows_per_part <= 0.
      RAISE EXCEPTION NEW /eacm/cx_facdett_pdf( iv_text = 'Il numero massimo di righe per blocco deve essere positivo.' ).
    ENDIF.

    DATA(lo_ixml) = cl_ixml_core=>create( ).
    DATA(lo_document) = lo_ixml->create_document( ).
    DATA(lo_factory) = lo_ixml->create_stream_factory( ).
    DATA(lo_input) = lo_factory->create_istream_xstring(
      string = iv_xml_data ).
    DATA(lo_parser) = lo_ixml->create_parser(
      stream_factory = lo_factory
      istream        = lo_input
      document       = lo_document ).

    IF lo_parser->parse( ) <> 0.
      RAISE EXCEPTION NEW /eacm/cx_facdett_pdf( iv_text = 'XML del dettaglio non analizzabile.' ).
    ENDIF.
    CLEAR: lo_parser, lo_input.

    DATA(lo_form) = lo_document->get_root_element( ).
    IF lo_form IS NOT BOUND.
      RAISE EXCEPTION NEW /eacm/cx_facdett_pdf( iv_text = 'XML del dettaglio: radice assente.' ).
    ENDIF.
    IF lo_form->get_name( ) <> 'Form'.
      RAISE EXCEPTION NEW /eacm/cx_facdett_pdf( iv_text = 'XML del dettaglio: attesa la radice Form.' ).
    ENDIF.

    DATA(lo_main) = xml_one( io_parent = lo_form iv_name = 'main' ).
    DATA(lo_clients) = xml_one( io_parent = lo_main iv_name = '_Clienti' ).
    DATA(lt_nodes) = xml_children( io_parent = lo_clients iv_name = 'cliente' ).

    IF lt_nodes IS INITIAL.
      RAISE EXCEPTION NEW /eacm/cx_facdett_pdf( iv_text = 'Nessun cliente presente nel dettaglio del facsimile.' ).
    ENDIF.

    "The input must be the original FDP XML, not a previously prepared part.
    IF xml_children( io_parent = lo_main iv_name = '_PrintControl' ) IS NOT INITIAL.
      RAISE EXCEPTION NEW /eacm/cx_facdett_pdf( iv_text = 'XML gia predisposto per la stampa a blocchi: usare XML FDP originale.' ).
    ENDIF.

    DATA(lo_print) = xml_add_value(
      io_document = lo_document io_parent = lo_main
      iv_name = '_PrintControl' iv_value = '' ).
    DATA(lo_offset) = xml_add_value(
      io_document = lo_document io_parent = lo_print
      iv_name = 'PageOffset' iv_value = '0' ).
    DATA(lo_grand_total) = xml_add_value(
      io_document = lo_document io_parent = lo_print
      iv_name = 'ShowGrandTotal' iv_value = '0' ).

    LOOP AT lt_nodes INTO DATA(lo_client).
      DATA(lo_code) = xml_one( io_parent = lo_client iv_name = 'kunrg' ).
      DATA(lo_container) = xml_one( io_parent = lo_client iv_name = '_Dettaglio' ).
      DATA(lt_details) = xml_children( io_parent = lo_container iv_name = 'lista' ).
      lv_expected_rows += lines( lt_details ).

      "Keep every original header: GrandTotal sums these original amounts.
      DATA(lo_client_print) = xml_add_value(
        io_document = lo_document io_parent = lo_client
        iv_name = '_PrintControl' iv_value = '' ).
      DATA(lo_active) = xml_add_value(
        io_document = lo_document io_parent = lo_client_print
        iv_name = 'Active' iv_value = '0' ).
      DATA(lo_show_total) = xml_add_value(
        io_document = lo_document io_parent = lo_client_print
        iv_name = 'ShowTotal' iv_value = '0' ).

      APPEND VALUE #(
        code       = lo_code->get_value( )
        details    = lt_details
        container  = lo_container
        active     = lo_active
        show_total = lo_show_total ) TO lt_clients.
    ENDLOOP.
    CLEAR lt_details.

    "Small reports retain the original one-document layout and pagination.
    IF lv_expected_rows <= gc_dett_rows_per_part.
      LOOP AT lt_clients INTO DATA(ls_small).
        xml_set_value( io_document = lo_document io_node = ls_small-active
                       iv_value = '1' ).
        xml_set_value( io_document = lo_document io_node = ls_small-show_total
                       iv_value = '1' ).
      ENDLOOP.
      xml_set_value( io_document = lo_document io_node = lo_grand_total
                     iv_value = '1' ).
      render_dett_part(
        EXPORTING io_document = lo_document iv_xdp_layout = iv_xdp_layout
                  iv_label = |Dettaglio completo, righe { lv_expected_rows }|
        IMPORTING ev_pdf = rv_pdf ev_pages = lv_pages ).
      RETURN.
    ENDIF.

    "Detach details once, preserving the original DOM nodes via references.
    LOOP AT lt_clients INTO DATA(ls_prepare).
      xml_clear_children( ls_prepare-container ).
    ENDLOOP.

    TRY.
        DATA(lo_merger) = cl_rspo_pdf_merger=>create_instance( ).
        DATA(lv_client_count) = lines( lt_clients ).

        LOOP AT lt_clients INTO DATA(ls_client).
          DATA(lv_client_index) = sy-tabix.
          DATA(lv_count) = lines( ls_client-details ).
          DATA(lv_first) = 1.
          xml_set_value( io_document = lo_document io_node = ls_client-active
                         iv_value = '1' ).

          "Also print a client without detail rows once, with its original total.
          DO.
            DATA(lv_last) = nmin(
              val1 = lv_first + gc_dett_rows_per_part - 1
              val2 = lv_count ).
            DATA(lv_is_last) = xsdbool( lv_last >= lv_count ).

            IF lv_count > 0.
              LOOP AT ls_client-details INTO DATA(lo_detail)
                FROM lv_first TO lv_last.
                ls_client-container->append_child( lo_detail ).
              ENDLOOP.
            ENDIF.

            xml_set_value(
              io_document = lo_document io_node = ls_client-show_total
              iv_value = COND #( WHEN lv_is_last = abap_true THEN '1' ELSE '0' ) ).
            xml_set_value(
              io_document = lo_document io_node = lo_grand_total
              iv_value = COND #(
                WHEN lv_is_last = abap_true AND lv_client_index = lv_client_count
                THEN '1' ELSE '0' ) ).
            xml_set_value(
              io_document = lo_document io_node = lo_offset
              iv_value = |{ lv_total_pages NUMBER = RAW }| ).

            lv_part_count += 1.
            DATA(lv_label) =
              |Parte { lv_part_count }, cliente { ls_client-code }, righe { lv_first }-{ lv_last }|.

            render_dett_part(
              EXPORTING io_document = lo_document iv_xdp_layout = iv_xdp_layout
                        iv_label = lv_label
              IMPORTING ev_pdf = lv_part_pdf ev_pages = lv_pages ).

            lo_merger->add_document( lv_part_pdf ).
            lv_total_pages += lv_pages.
            IF lv_count > 0.
              lv_rendered_rows += lv_last - lv_first + 1.
            ENDIF.
            CLEAR lv_part_pdf.
            xml_clear_children( ls_client-container ).

            IF lv_is_last = abap_true.
              EXIT.
            ENDIF.
            lv_first = lv_last + 1.
          ENDDO.

          xml_set_value( io_document = lo_document io_node = ls_client-active
                         iv_value = '0' ).
        ENDLOOP.

        IF lv_rendered_rows <> lv_expected_rows.
          RAISE EXCEPTION NEW /eacm/cx_facdett_pdf( iv_text = |Righe elaborate { lv_rendered_rows }, attese { lv_expected_rows }. PDF non salvato.| ).
        ENDIF.

        "Publish the result only after every part and the merge succeed.
        DATA(lv_complete_pdf) = lo_merger->merge_documents( ).
        IF xstrlen( lv_complete_pdf ) < 5.
          RAISE EXCEPTION NEW /eacm/cx_facdett_pdf( iv_text = 'Merge del dettaglio: risultato vuoto o troppo corto.' ).
        ENDIF.
        IF lv_complete_pdf(5) <> gc_pdf_prefix.
          RAISE EXCEPTION NEW /eacm/cx_facdett_pdf( iv_text = 'Merge del dettaglio: firma PDF non valida.' ).
        ENDIF.
        rv_pdf = lv_complete_pdf.

      CATCH cx_rspo_pdf_merger INTO DATA(lx_merge).
        RAISE EXCEPTION NEW /eacm/cx_facdett_pdf( iv_text  = |Merge dettaglio fallito: documento { lx_merge->document_index }, | &&
                                                             |codice { lx_merge->error_code }: { lx_merge->error_text }|
                                                  previous = lx_merge ).
    ENDTRY.

  ENDMETHOD.


  METHOD render_dett_part.
    DATA lv_xml TYPE xstring.
    DATA lv_trace TYPE string.
    CLEAR: ev_pdf, ev_pages.

    DATA(lo_ixml) = cl_ixml_core=>create( ).
    DATA(lo_factory) = lo_ixml->create_stream_factory( ).
    DATA(lo_output) = lo_factory->create_ostream_xstring( string = lv_xml ).
    DATA(lo_renderer) = lo_ixml->create_renderer(
      document = io_document ostream = lo_output ).
    IF lo_renderer->render( ) <> 0.
      RAISE EXCEPTION NEW /eacm/cx_facdett_pdf( iv_text = |Serializzazione XML fallita: { iv_label }| ).
    ENDIF.
    CLEAR: lo_renderer, lo_output.

    TRY.
        cl_fp_ads_util=>render_pdf(
          EXPORTING
            iv_xml_data   = lv_xml
            iv_xdp_layout = iv_xdp_layout
            iv_locale     = 'it_IT'
            is_options    = VALUE #( trace_level = gc_dett_trace_level )
          IMPORTING
            ev_pdf          = ev_pdf
            ev_pages        = ev_pages
            ev_trace_string = lv_trace ).
      CATCH cx_fp_ads_util INTO DATA(lx_ads).
        DATA(lv_error) =
          |ADS: { iv_label }, XML { xstrlen( lv_xml ) } bytes: { lx_ads->get_text( ) }|.
        DATA(lo_previous) = lx_ads->previous.
        WHILE lo_previous IS BOUND.
          lv_error = lv_error && cl_abap_char_utilities=>newline &&
                     lo_previous->get_text( ).
          lo_previous = lo_previous->previous.
        ENDWHILE.
        IF lv_trace IS NOT INITIAL.
          lv_error = lv_error && cl_abap_char_utilities=>newline && lv_trace.
        ENDIF.
        RAISE EXCEPTION NEW /eacm/cx_facdett_pdf( iv_text  = lv_error
                                                  previous = lx_ads ).
    ENDTRY.

    IF xstrlen( ev_pdf ) < 5 OR ev_pages <= 0.
      RAISE EXCEPTION NEW /eacm/cx_facdett_pdf( iv_text = |ADS non ha restituito un PDF valido con pagine: { iv_label }| ).
    ENDIF.
    IF ev_pdf(5) <> gc_pdf_prefix.
      RAISE EXCEPTION NEW /eacm/cx_facdett_pdf( iv_text = |Firma PDF non valida: { iv_label }| ).
    ENDIF.
  ENDMETHOD.


  METHOD xml_children.
    IF io_parent IS NOT BOUND.
      RETURN.
    ENDIF.
    DATA(lo_child) = io_parent->get_first_child( ).
    WHILE lo_child IS BOUND.
      IF lo_child->get_type( ) = if_ixml_node=>co_node_element
         AND lo_child->get_name( ) = iv_name.
        APPEND lo_child TO rt_nodes.
      ENDIF.
      lo_child = lo_child->get_next( ).
    ENDWHILE.
  ENDMETHOD.


  METHOD xml_one.
    DATA(lt_nodes) = xml_children( io_parent = io_parent iv_name = iv_name ).
    IF lines( lt_nodes ) <> 1.
      RAISE EXCEPTION NEW /eacm/cx_facdett_pdf( iv_text = |Struttura XML inattesa: { iv_name }, occorrenze { lines( lt_nodes ) }, attesa 1.| ).
    ENDIF.
    ro_node = lt_nodes[ 1 ].
  ENDMETHOD.


  METHOD xml_clear_children.
    DATA(lo_child) = io_parent->get_first_child( ).
    WHILE lo_child IS BOUND.
      DATA(lo_next) = lo_child->get_next( ).
      io_parent->remove_child( lo_child ).
      lo_child = lo_next.
    ENDWHILE.
  ENDMETHOD.


  METHOD xml_add_value.
    DATA(lo_element) = io_document->create_element( name = iv_name ).
    io_parent->append_child( lo_element ).
    ro_node = lo_element.
    IF iv_value IS NOT INITIAL.
      xml_set_value( io_document = io_document io_node = ro_node
                     iv_value = iv_value ).
    ENDIF.
  ENDMETHOD.


  METHOD xml_set_value.
    xml_clear_children( io_node ).
    DATA(lo_text) = io_document->create_text(
      text = iv_value
    ).
    io_node->append_child( lo_text ).
  ENDMETHOD.


  METHOD get_pdfd.

    DATA(lo_fdp_api) = cl_fp_fdp_services=>get_instance(
      iv_max_depth          = 1
      iv_service_definition = '/EACM/SV_ZPRIM'
    ).

    DATA(lt_keys) = lo_fdp_api->get_keys( ).

    lt_keys[ name = 'BUKRS' ]-value = iv_bukrs.
    lt_keys[ name = 'GJAHR' ]-value = iv_gjahr.
    lt_keys[ name = 'ZIDFS' ]-value = iv_zidfs.

    DATA(lv_data) = lo_fdp_api->read_to_xml_v2(
      it_select = lt_keys
    ).

    IF lv_data IS INITIAL.
      CLEAR rv_pdf.
      RETURN.
    ENDIF.

    DATA(lo_reader) = cl_fp_form_reader=>create_form_reader(
      '/EACM/FR_ZPRIM'
    ).

    DATA(ls_layout) = lo_reader->get_layout( ).
    DATA: lv_pages        TYPE i,
          lv_trace_string TYPE string.

*    TRY.
    cl_fp_ads_util=>render_pdf(
      EXPORTING
        iv_xml_data   = lv_data
        iv_xdp_layout = ls_layout
*        iv_locale     = 'en_US'
        iv_locale     = 'it_IT'
      IMPORTING
        ev_pdf        = rv_pdf
        ev_pages        = lv_pages
        ev_trace_string = lv_trace_string
    ).
*      CATCH cx_root INTO DATA(lo_root).
*        DATA(msg) = lo_root->get_longtext( ).
*    ENDTRY.


  ENDMETHOD.


  METHOD generate_and_store.
    DATA(lv_pdf) = get_pdf(
      iv_bukrs = iv_bukrs
      iv_gjahr = iv_gjahr
      iv_zidfs = iv_zidfs
      iv_service_definition = '/EACM/SV_ZPRIM'
      iv_formname  = '/EACM/FR_ZPRIM'
    ).

    IF lv_pdf IS INITIAL.
      RETURN.
    ENDIF.

*    DATA(lv_file_name) = |{ iv_bukrs }_{ iv_gjahr }_{ iv_zidfs }_output.pdf|.
    SELECT SINGLE FROM /eacm/zprim
    FIELDS zcdaz, zamcf
    WHERE bukrs = @iv_bukrs
    AND gjahr = @iv_gjahr
    AND zidfs = @iv_zidfs
    INTO @DATA(ls_zprim).
    DATA(lv_file_name) = |{ ls_zprim-zcdaz }_{ ls_zprim-zamcf }_{ iv_zidfs }.pdf|.

    UPDATE /eacm/zprim
      SET file_name  = @lv_file_name,
          mime_type  = 'application/pdf',
          attachment = @lv_pdf
      WHERE bukrs = @iv_bukrs
        AND gjahr = @iv_gjahr
        AND zidfs = @iv_zidfs.
    UPDATE /eacm/prim_run
      SET file_name  = @lv_file_name,
          mime_type  = 'application/pdf',
          attachment = @lv_pdf
      WHERE bukrs = @iv_bukrs
        AND gjahr = @iv_gjahr
        AND zidfs = @iv_zidfs.
    COMMIT WORK AND WAIT.
  ENDMETHOD.


  METHOD generate_and_store_dett.
    DATA(lv_pdf) = get_pdf(
      iv_bukrs = iv_bukrs
      iv_gjahr = iv_gjahr
      iv_zidfs = iv_zidfs
      iv_service_definition = '/EACM/FACDETT_SRV'
      iv_formname  = '/EACM/FR_ZPRIM_DETT'
    ).

    IF lv_pdf IS INITIAL.
      RETURN.
    ENDIF.

    SELECT SINGLE FROM /eacm/zprim
    FIELDS zcdaz, zamcf
    WHERE bukrs = @iv_bukrs
    AND gjahr = @iv_gjahr
    AND zidfs = @iv_zidfs
    INTO @DATA(ls_zprim).

    IF strlen( ls_zprim-zcdaz ) >= 4.
      DATA(lv_vkorg) = substring(
          val = ls_zprim-zcdaz
          off = strlen( ls_zprim-zcdaz ) - 4
          len = 4
        ).
    ELSE.
      CLEAR lv_vkorg.
    ENDIF.

    DATA(lv_file_name) = |RIEP-{ ls_zprim-zcdaz }-{ lv_vkorg }-{ ls_zprim-zamcf }-{ iv_zidfs }.pdf|.

    UPDATE /eacm/zprim
      SET file_name_d  = @lv_file_name,
          mime_type  = 'application/pdf',
          attachment_d = @lv_pdf
      WHERE bukrs = @iv_bukrs
        AND gjahr = @iv_gjahr
        AND zidfs = @iv_zidfs.
    UPDATE /eacm/prim_run
      SET file_name_d  = @lv_file_name,
          mime_type  = 'application/pdf',
          attachment_d = @lv_pdf
      WHERE bukrs = @iv_bukrs
        AND gjahr = @iv_gjahr
        AND zidfs = @iv_zidfs.
    COMMIT WORK AND WAIT.
  ENDMETHOD.
ENDCLASS.
