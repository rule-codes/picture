#if Drawing
    package import Picture

    extension Picture.Drawing {
        package actor Owner {
            let kept = Picture.Kept()

            package init() {}
        }
    }

    extension Picture.Drawing.Owner {
        package func make(_ making: Picture.Making) throws(Typesetting.Error) -> Picture {
            try making.picture(kept)
        }
    }
#endif
