// Native font coverage only. The caller provides a zeroed 1024 x 56 byte mask.
#ifndef __APPLE__
#ifdef _WIN32
#include <windows.h>
#else
#include <ft2build.h>
#include FT_FREETYPE_H
#include <hb-ft.h>
#include <fontconfig/fontconfig.h>
#endif
uint64_t room_mask(uint64_t size,uint64_t bold,const uint8_t *bytes,uint64_t length,
                   uint8_t *mask,uint64_t capacity) {
    if (!size || size>36 || !length || length>1024 || capacity!=1024*56) return 0;
#ifdef _WIN32
    WCHAR text[1024];
    int count=MultiByteToWideChar(CP_UTF8,MB_ERR_INVALID_CHARS,(const char *)bytes,(int)length,text,1024);
    if (!count) return 0;
    HDC dc=CreateCompatibleDC(NULL);
    if (!dc) return 0;
    BITMAPINFO info={0};
    info.bmiHeader=(BITMAPINFOHEADER){.biSize=sizeof(BITMAPINFOHEADER),.biWidth=1024,.biHeight=-56,
        .biPlanes=1,.biBitCount=32,.biCompression=BI_RGB};
    void *pixels=NULL;
    HBITMAP bmp=CreateDIBSection(dc,&info,DIB_RGB_COLORS,&pixels,NULL,0);
    HFONT font=CreateFontW(-(int)size,0,0,0,bold?FW_BOLD:FW_NORMAL,0,0,0,DEFAULT_CHARSET,
        0,0,ANTIALIASED_QUALITY,0,L"Georgia");
    SIZE extent={0};
    if (bmp && font && pixels) {
        SelectObject(dc,bmp);
        SelectObject(dc,font);
        memset(pixels,0,capacity*4);
        SetTextColor(dc,RGB(255,255,255));
        SetBkMode(dc,TRANSPARENT);
        GetTextExtentPoint32W(dc,text,count,&extent);
        TextOutW(dc,0,(56-extent.cy)/2,text,count);
        GdiFlush();
        for (size_t i=0;i<capacity;i++) mask[i]=((uint8_t *)pixels)[4*i];
    }
    DeleteDC(dc);
    if (font) DeleteObject(font);
    if (bmp) DeleteObject(bmp);
    return extent.cx;
#else
    FT_Library lib;
    FT_Face face;
    if (FT_Init_FreeType(&lib)) return 0;
    FcPattern *query=FcNameParse((const FcChar8 *)(bold?"DejaVu Serif:style=Bold":"DejaVu Serif:style=Book"));
    if (!query) { FT_Done_FreeType(lib); return 0; }
    FcConfigSubstitute(NULL,query,FcMatchPattern);
    FcDefaultSubstitute(query);
    FcResult result;
    FcPattern *match=FcFontMatch(NULL,query,&result);
    FcPatternDestroy(query);
    FcChar8 *path=NULL;
    int loaded=match && FcPatternGetString(match,FC_FILE,0,&path)==FcResultMatch &&
               FT_New_Face(lib,(const char *)path,0,&face)==0;
    if (match) FcPatternDestroy(match);
    if (!loaded) { FT_Done_FreeType(lib); return 0; }
    FT_Set_Pixel_Sizes(face,0,(unsigned)size);
    hb_font_t *font=hb_ft_font_create_referenced(face);
    hb_buffer_t *buffer=hb_buffer_create();
    hb_buffer_add_utf8(buffer,(const char *)bytes,length,0,length);
    hb_buffer_guess_segment_properties(buffer);
    hb_shape(font,buffer,NULL,0);
    unsigned count;
    hb_glyph_info_t *glyph=hb_buffer_get_glyph_infos(buffer,&count);
    hb_glyph_position_t *pos=hb_buffer_get_glyph_positions(buffer,NULL);
    int pen=0, baseline=28+(face->size->metrics.ascender+face->size->metrics.descender)/128;
    for (unsigned i=0;i<count;i++) {
        if (!FT_Load_Glyph(face,glyph[i].codepoint,FT_LOAD_RENDER)) {
            FT_GlyphSlot g=face->glyph;
            int left=(pen+pos[i].x_offset)/64+g->bitmap_left;
            int top=baseline-g->bitmap_top-pos[i].y_offset/64;
            for (int y=0;y<(int)g->bitmap.rows;y++) for (int x=0;x<(int)g->bitmap.width;x++)
                if ((unsigned)(x+left)<1024 && (unsigned)(y+top)<56 && g->bitmap.pixel_mode==FT_PIXEL_MODE_GRAY)
                    mask[(y+top)*1024+x+left]=g->bitmap.buffer[y*g->bitmap.pitch+x];
        }
        pen+=pos[i].x_advance;
    }
    hb_buffer_destroy(buffer);
    hb_font_destroy(font);
    FT_Done_Face(face);
    FT_Done_FreeType(lib);
    return pen>0?(pen+63)/64:0;
#endif
}
#endif
