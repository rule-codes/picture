#if Coder
    import IETF_RFC_9923_Test_Support
    public import Picture
    import Picture_Coder

    extension Picture {
        public var digest: UInt64 {
            do throws(Picture.Coder.Error) {
                let bytes = try self.bytes()
                return IETF.RFC.`9923`.`FNV-1a`<UInt64>.hash(bytes.lazy.map { UInt8($0) })
            } catch {
                return 0
            }
        }
    }
#endif
