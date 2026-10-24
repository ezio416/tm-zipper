// Ported to Angelscript from https://www.nayuki.io/page/simple-deflate-decompressor
// Copyright (c) Project Nayuki (MIT License)

class BitInputStream {
    /*
    A stream of bits that can be read. Because they come from an underlying byte stream,
    the total number of bits is always a multiple of 8. Bits are packed in little endian within
    a byte. For example, the byte 0x87 reads as the sequence of bits [1,1,1,0,0,0,0,1].
    */


    // ---- Fields ----

    // The underlying byte stream to read from.
    MemoryBuffer@ _input;

    // Either in the range [0x00, 0xFF] if bits are available, or -1 if end of stream is reached.
    int _current_byte;

    // Number of remaining bits in the current byte, in the range [0, 8).
    int8 _num_bits_remaining;


    // ---- Constructor ----

    BitInputStream(MemoryBuffer@ inp) {
        /*
        Constructs a bit input stream based on the given byte input stream.
        */
        @_input = inp;
        _input.Seek(0x0);
        _current_byte = 0;
        _num_bits_remaining = 0;
    }


    // ---- Methods ----

    int get_bit_position() const {
        /*
        Returns the current bit position, which ascends from 0 to 7 as bits are read.
        */
        if (_num_bits_remaining < 0 or _num_bits_remaining > 7) {
            throw("Unreachable state");
        }
        return - _num_bits_remaining % 8;
    }

    int read_bit_maybe() {
        /*
        Reads a bit from this stream. Returns 0 or 1 if a bit is available, or -1 if
        the end of stream is reached. The end of stream always occurs on a byte boundary.
        */
        if (_current_byte == -1) {
            return -1;
        }
        if (_num_bits_remaining == 0) {
            // _input.Seek(_input.GetPosition() + 0x1);  why don't I need this?
            _current_byte = _input.ReadUInt8();
            if (_current_byte == -1) {
                return -1;
            }
            if (_current_byte < 0 or _current_byte > 255) {
                throw("Unreachable Value");
            }
            _num_bits_remaining = 8;
        }
        if (_num_bits_remaining <= 0) {
            throw("Unreachable state");
        }
        _num_bits_remaining--;
        return (_current_byte >> (7 - _num_bits_remaining)) & 1;
    }

    uint read_uint(int numbits) {
        /*
        Reads the given number of bits from this stream,
        packing them in little endian as an unsigned integer.
        */
        if (numbits < 0 or numbits > 15) {
            throw("Number of bits out of range");
        }
        uint result = 0;
        for (int i = 0; i < numbits; i++) {
            int bit = read_bit_maybe();
            if (bit == -1) {
                throw("Unexpected end of stream");
            }
            result |= bit << i;
        }
        // print("read " + numbits + "-bit uint: " + result);
        return result;
    }

    void close() {
        /*
        Closes this stream and the underlying input stream.
        */
        // _input.close();  // don't need to do anything in AS
        _current_byte = -1;
        _num_bits_remaining = 0;
    }
}

class CanonicalCode {
    /*
    A canonical Huffman code, where the code values for each symbol is
    derived from a given sequence of code lengths. This data structure is
    immutable. This could be transformed into an explicit Huffman code tree.

    Example:
      Code lengths (canonical code):
        Symbol A: 1
        Symbol B: 0 (no code)
        Symbol C: 3
        Symbol D: 2
        Symbol E: 3

      Generated Huffman codes:
        Symbol A: 0
        Symbol B: (Absent)
        Symbol C: 110
        Symbol D: 10
        Symbol E: 111

      Huffman code tree:
          .
         / \
        A   .
           / \
          D   .
             / \
            C   E
    */


    // ---- Field ----

    // This dictionary maps Huffman codes to symbol values. Each key is the
    // Huffman code padded with a 1 bit at the beginning to disambiguate codes
    // of different lengths (e.g. otherwise we can't distinguish b01 from
    // 0b0001). For the example of codelengths=[1,0,3,2,3], we would have:
    //     0b1_0 -> 0
    //    0b1_10 -> 3
    //   0b1_110 -> 2
    //   0b1_111 -> 4
    dictionary _code_bits_to_symbol;


    // ---- Constructor ----

    CanonicalCode(const uint[]&in codelengths) {
        /*
        Constructs a canonical Huffman code from the given list of symbol code lengths.
        Each code length must be non-negative. Code length 0 means no code for the symbol.
        The collection of code lengths must represent a proper full Huffman code tree.
        Examples of code lengths that result in correct full Huffman code trees:
        - [1, 1] (result: A=0, B=1)
        - [2, 2, 1, 0, 0, 0] (result: A=10, B=11, C=0)
        - [3, 3, 3, 3, 3, 3, 3, 3] (result: A=000, B=001, C=010, ..., H=111)
        Examples of code lengths that result in under-full Huffman code trees:
        - [0, 2, 0] (result: B=00, unused=01, unused=1)
        - [0, 1, 0, 2] (result: B=0, D=10, unused=11)
        Examples of code lengths that result in over-full Huffman code trees:
        - [1, 1, 1] (result: A=0, B=1, C=overflow)
        - [1, 1, 2, 2, 3, 3, 3, 3] (result: A=0, B=1, C=overflow, ...)
        */

        // Check argument values
        for (uint i = 0; i < codelengths.Length; i++) {
            if (codelengths[i] < 0) {
                throw("Negative code length");
            }
        }

        _code_bits_to_symbol.DeleteAll();

        /*
        Allocate code values to symbols. Symbols are processed in the order
        of shortest code length first, breaking ties by lowest symbol value.
        */
        int nextcode = 0;
        int maxcodelength = 0;
        for (uint i = 0; i < codelengths.Length; i++) {
            maxcodelength = Math::Max(maxcodelength, codelengths[i]);
        }
        for (int codelength = 1; codelength <= maxcodelength; codelength++) {
            nextcode <<= 1;
            int startbit = 1 << codelength;
            for (uint symbol = 0; symbol < codelengths.Length; symbol++) {
                int cl = codelengths[symbol];
                if (cl != codelength) {
                    continue;
                }
                if (nextcode >= startbit) {
                    throw("This canonical code produces an over-full Huffman code tree");
                }
                _code_bits_to_symbol.Set(tostring(startbit | nextcode), symbol);
                nextcode++;
            }
        }
        if (nextcode != 1 << maxcodelength) {
            throw("This canonical code produces an under-full Huffman code tree");
        }
    }


    // ---- Methods ----

    int decode_next_symbol(BitInputStream@ inp) {
        /*
        Decodes the next symbol from the given bit input stream based on this
        canonical code. The returned symbol value is in the range [0, len(codelengths)).
        */
        int codebits = 1;  // The start bit
        while (true) {
            /*
            Accumulate one bit at a time on the right side until a match is found
            in the code_bits_to_symbol dictionary. Because the Huffman code tree is
            full, this loop must terminate after at most max(codelengths) iterations.
            */
            codebits = (codebits << 1) | inp.read_uint(1);
            int result = -1;
            if (_code_bits_to_symbol.Get(tostring(codebits), result) and result != -1) {
                return result;
            }
        }
        return 0;  // for AS compiler
    }

    string ToString() {  // TODO ToString()
        /*
        Returns a string representation of this canonical code,
        useful for debugging only, and the format is subject to change.
        */
        string[] arr;

        // arr = "Code {}: Symbol {}".format(bin(codebits)[3:], symbol) for (codebits, symbol) in sorted(self._code_bits_to_symbol.items());

        return Text::Join(arr, "\n") + "\n";
    }
}

class ByteHistory {
    /*
    Stores a finite recent history of a byte stream. Useful as an implicit
    dictionary for Lempel-Ziv schemes.
    */


    // ---- Fields ----

    // Maximum number of bytes stored in this history.
    int _size;

    // Circular buffer of byte data.
    MemoryBuffer@ _data;

    // Index of next byte to write to, always in the range [0, len(_data)).
    int _index;


    // ---- Constructor ----

    ByteHistory(int size) {
        /*
        Constructs a byte history of the given size.
        */
        if (size < 1) {
            throw("Size must be positive");
        }
        _size = size;
        @_data = MemoryBuffer();
        _index = 0;
    }


    // ---- Methods ----

    void append(int b) {
        /*
        Appends the given byte to this history.
        This overwrites the byte value at `size` positions ago.
        */
        if (_data.GetSize() < uint(_size)) {
            _data.Resize(_data.GetSize() + 0x1);
            _data.Seek(_data.GetSize() - 0x1);
            _data.Write(uint8(0));  // Dummy value
        }
        if (_index < 0 or uint(_index) >= _data.GetSize()) {
            throw("Unreachable state");
        }
        _data.Seek(_index);
        _data.Write(uint8(b));
        _index = (_index + 1) % _size;
    }

    void copy(int dist, int count, MemoryBuffer@ outp) {
        /*
        Copies `count` bytes starting at `dist` bytes ago to the
        given output stream and also back into this buffer itself.
        Note that if the count exceeds the distance, then some of the output
        data will be a copy of data that was copied earlier in the process.
        */
        if (count < 0 or dist < 1 or uint(dist) > _data.GetSize()) {
            throw("Invalid count or distance");
        }

        int readindex = (_size + _index - dist) % _size;
        for (int i = 0; i++ < count;) {
            _data.Seek(readindex);
            uint8 b = _data.ReadUInt8();
            readindex = (readindex + 1) % _size;
            outp.Resize(outp.GetSize() + 0x1);
            outp.Seek(outp.GetSize() - 0x1);
            outp.Write(b);
            append(b);
        }
    }
}

class Decompressor {
    /*
    Decompresses raw DEFLATE data (without zlib or gzip container) into bytes.
    */


    // ---- Public functions ----

    // @staticmethod
    MemoryBuffer@ decompress_to_bytes(BitInputStream@ inp) {
        /*
        Reads from the given input stream, decompresses the data, and returns a new byte list.
        */
        MemoryBuffer outp;
        decompress_to_stream(inp, outp);
        return outp;
    }

    // @staticmethod
    void decompress_to_stream(BitInputStream@ inp, MemoryBuffer@ outp) {
        /*
        Reads from the given input stream, decompresses
        the data, and writes to the given output stream.
        */
        Decompressor(inp, outp);
    }


    // ---- Private implementation ----

    // -- Fields --

    BitInputStream@ _input;
    MemoryBuffer@ _output;
    ByteHistory@ _dictionary;


    // -- Constructor --

    Decompressor(BitInputStream@ inp, MemoryBuffer@ outp) {
        /*
        Constructor, which immediately performs decompression
        */

        // Initialize fields
        @_input = inp;
        @_output = outp;
        @_dictionary = ByteHistory(32 * 1024);

        // Initialize "constants" (AS array thing)
        uint[] codelengths;
        uint i;
        for (i = 0; i < 144; i++) {
            codelengths.InsertLast(8);
        }
        for (i = 0; i < 112; i++) {
            codelengths.InsertLast(9);
        }
        for (i = 0; i < 24; i++) {
            codelengths.InsertLast(7);
        }
        for (i = 0; i < 8; i++) {
            codelengths.InsertLast(8);
        }
        @_FIXED_LITERAL_LENGTH_CODE = CanonicalCode(codelengths);

        codelengths.Resize(32);
        for (i = 0; i < 32; i++) {
            codelengths[i] = 5;
        }
        @_FIXED_DISTANCE_CODE = CanonicalCode(codelengths);

        _input._input.Seek(0x0);

        // Process the stream of blocks
        while (true) {
            // Read the block header
            bool isfinal = _input.read_uint(1) != 0;  // bfinal
            uint type = _input.read_uint(2);  // btype

            // Decompress rest of block based on the type
            if (type == 0) {
                _decompress_uncompressed_block();
            } else if (type == 1) {
                _decompress_huffman_block(_FIXED_LITERAL_LENGTH_CODE, _FIXED_DISTANCE_CODE);
            } else if (type == 2) {
                CanonicalCode@[] codes = _decode_huffman_codes();
                _decompress_huffman_block(codes[0], codes[1]);  // litlencode, distcode
            } else if (type == 3) {
                throw("Reserved block type");
            } else {
                throw("Unreachable value");
            }
            if (isfinal) {
                break;
            }
        }
    }


    // -- Constants: The code trees for static Huffman codes (btype = 1) --

    // CanonicalCode@ _FIXED_LITERAL_LENGTH_CODE = CanonicalCode([8]*144 + [9]*112 + [7]*24 + [8]*8);
    CanonicalCode@ _FIXED_LITERAL_LENGTH_CODE;

    // CanonicalCode@ _FIXED_DISTANCE_CODE = CanonicalCode([5] * 32);
    CanonicalCode@ _FIXED_DISTANCE_CODE;


    // -- Method: Reading and decoding dynamic Huffman codes (btype = 2) --

    /*
    Reads from the bit input stream, decodes the Huffman code
    specifications into code trees, and returns the trees.
    */
    CanonicalCode@[] _decode_huffman_codes() {
        uint numlitlencodes = _input.read_uint(5) + 257;  // hlit + 257
        uint numdistcodes = _input.read_uint(5) + 1;      // hdist + 1

        uint numcodelencodes = _input.read_uint(4) + 4;   // hclen + 4
        uint[] codelencodelen = array<uint>(19, 0);  // This list is filled in a strange order
        codelencodelen[16] = _input.read_uint(3);
        codelencodelen[17] = _input.read_uint(3);
        codelencodelen[18] = _input.read_uint(3);
        codelencodelen[0] = _input.read_uint(3);
        for (uint i = 0; i < numcodelencodes - 4; i++) {
            uint j = (i % 2 == 0) ? (8 + i / 2) : (7 - i / 2);
            codelencodelen[j] = _input.read_uint(3);
        }

        // Create the code length code
        auto codelencode = CanonicalCode(codelencodelen);

        // Read the main code lengths and handle runs
        int[] codelens;
        while (codelens.Length < numlitlencodes + numdistcodes) {
            int sym = codelencode.decode_next_symbol(_input);
            if (0 <= sym and sym <= 15) {
                codelens.InsertLast(sym);
            } else {
                int runLen;
                int runVal = 0;
                if (sym == 16) {
                    if (codelens.IsEmpty()) {
                        throw("No code length value to copy");
                    }
                    runLen = _input.read_uint(2) + 3;
                    runVal = codelens[codelens.Length - 1];
                } else if (sym == 17) {
                    runLen = _input.read_uint(3) + 3;
                } else if (sym == 18) {
                    runLen = _input.read_uint(7) + 11;
                } else {
                    throw("Symbol out of range");
                }
                for (int i = 0; i < runLen; i++) {
                    codelens.InsertLast(runVal);
                }
            }
        }
        if (codelens.Length > numlitlencodes + numdistcodes) {
            throw("Run exceeds number of codes");
        }

        // Create literal-length code tree
        uint[] litlencodelen;
        for (uint i = 0; i < numlitlencodes; i++) {
            litlencodelen.InsertLast(codelens[i]);
        }
        if (litlencodelen[256] == 0) {
            throw("End-of-block symbol has zero code length");
        }
        auto litlencode = CanonicalCode(litlencodelen);

        // Create distance code tree with some extra processing
        uint[] distcodelen;
        for (uint i = numlitlencodes; i < codelens.Length; i++) {
            distcodelen.InsertLast(codelens[i]);
        }
        CanonicalCode@ distcode;
        if (distcodelen.Length == 1 and distcodelen[0] == 0) {
            // Empty distance code; the block shall be all literal symbols
        } else {
            // Get statistics for upcoming logic
            int onecount = 0;
            int otherpositivecount = 0;
            for (uint i = 0; i < distcodelen.Length; i++) {
                if (distcodelen[i] == 1) {
                    onecount++;
                } else if (distcodelen[i] > 1) {
                    otherpositivecount++;
                }
            }

            // Handle the case where only one distance code is defined
            if (onecount == 1 and otherpositivecount == 0) {
                // Add a dummy invalid code to make the Huffman tree complete
                for (uint i = distcodelen.Length; i < 32; i++) {
                    distcodelen.InsertLast(0);
                }
                distcodelen[31] = 1;
            }
            @distcode = CanonicalCode(distcodelen);
        }

        return { litlencode, distcode };
    }


    // -- Methods: Block decompression --

    // Handles and copies an uncompressed block from the bit input stream.
    void _decompress_uncompressed_block() {
        // Discard bits to align to byte boundary
        while (_input.get_bit_position() != 0) {
            _input.read_uint(1);
        }

        // Read length
        uint len = _input.read_uint(16);
        uint nlen = _input.read_uint(16);
        if (len ^ 0xFFFF != nlen) {
            throw("Invalid length in uncompressed block");
        }

        // Copy bytes
        for (uint i = 0; i++ < len;) {
            uint b = _input.read_uint(8);  // Byte is aligned
            _output.Write(uint8(b));
            _dictionary.append(b);
        }
    }

    // Decompresses a Huffman-coded block from the bit input stream based on the given Huffman codes.
    void _decompress_huffman_block(CanonicalCode@ litlencode, CanonicalCode@ distcode) {
        // litlencode cannot be None, but distcode is allowed to be None
        while (true) {
            int sym = litlencode.decode_next_symbol(_input);
            if (sym == 256) {  // End of block
                break;
            }

            if (sym < 256) {  // Literal byte
                _output.Write(uint8(sym));
                _dictionary.append(sym);
            } else {  // Length and distance for copying
                int run = _decode_run_length(sym);
                if (run < 3 or run > 258) {
                    throw("Invalid run length");
                }
                if (distcode is null) {
                    throw("Length symbol encountered with empty distance code");
                }
                int distsym = distcode.decode_next_symbol(_input);
                int dist = _decode_distance(distsym);
                if (dist < 1 or dist > 32768) {
                    throw("Invalid distance");
                }
                _dictionary.copy(dist, run, _output);
            }
        }
    }

    // -- Methods: Symbol decoding --

    // Returns the run length based on the given symbol and possibly reading more bits.
    int _decode_run_length(int sym) {
        /*
        Symbols outside the range cannot occur in the bit stream;
        they would indicate that the decompressor is buggy
        */
        if (sym < 257 or sym > 287) {
            throw("Invalid run length symbol: " + sym);
        }

        if (sym <= 264) {
            return sym - 254;
        } else if (sym <= 284) {
            int numextrabits = (sym - 261) / 4;
            return (((sym - 265) % 4 + 4) << numextrabits) + 3 + _input.read_uint(numextrabits);
        } else if (sym == 285) {
            return 258;
        } else {  // sym is 286 or 287
            throw("Reserved length symbol: " + sym);
        }
        return 0;  // for AS compiler
    }

    // Returns the distance based on the given symbol and possibly reading more bits.
    int _decode_distance(int sym) {
        /*
        Symbols outside the range cannot occur in the bit stream;
        they would indicate that the decompressor is buggy
        */
        if (sym < 0 or sym > 31) {
            throw("Invalid distance symbol: " + sym);
        }

        if (sym <= 3) {
            return sym + 1;
        } else if (sym <= 29) {
            int numextrabits = sym / 2 - 1;
            return ((sym % 2 + 2) << numextrabits) + 1 + _input.read_uint(numextrabits);
        } else {  // sym is 30 or 31
            throw("Reserved distance symbol: " + sym);
        }
        return 0;  // for AS compiler
    }
}
